import Darwin
import Foundation
import IOKit

// MARK: - Shared Read-only AppleSMC Client (no admin privileges required)

private struct SMCVersion {
    var major: CChar = 0
    var minor: CChar = 0
    var build: CChar = 0
    var reserved: CChar = 0
    var release: UInt16 = 0
}

private struct SMCPLimitData {
    var version: UInt16 = 0
    var length: UInt16 = 0
    var cpuPLimit: UInt32 = 0
    var gpuPLimit: UInt32 = 0
    var memPLimit: UInt32 = 0
}

private struct SMCKeyInfoData {
    var dataSize: UInt32 = 0
    var dataType: UInt32 = 0
    var dataAttributes: UInt8 = 0
    var pad1: UInt8 = 0
    var pad2: UInt8 = 0
    var pad3: UInt8 = 0
}

private typealias SMCBytes = (
    UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
    UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
    UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
    UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8
)

private struct SMCKeyData {
    var key: UInt32 = 0
    var vers = SMCVersion()
    var versPad: UInt16 = 0
    var pLimitData = SMCPLimitData()
    var keyInfo = SMCKeyInfoData()
    var result: UInt8 = 0
    var status: UInt8 = 0
    var data8: UInt8 = 0
    var data8Pad: UInt8 = 0
    var data32: UInt32 = 0
    var bytes: SMCBytes = (
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    )
}

struct SMCPowerReading: Sendable {
    var dcInWatts: Double?
    var systemTotalWatts: Double?
    var batteryRailWatts: Double?
}

final class ReadOnlySMC {
    private var connection: io_connect_t = 0
    private var isOpen = false

    init() {
        guard MemoryLayout<SMCKeyData>.size == 80 else { return }
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return }
        defer { IOObjectRelease(service) }
        if IOServiceOpen(service, mach_task_self_, 0, &connection) == KERN_SUCCESS {
            isOpen = true
        }
    }

    deinit {
        if isOpen {
            IOServiceClose(connection)
        }
    }

    func readFans() -> [FanReading] {
        guard isOpen else { return [] }
        guard let fanCountDouble = readNumericKey("FNum"),
              fanCountDouble.isFinite,
              fanCountDouble >= 1,
              fanCountDouble <= 8 else { return [] }
        let count = Int(fanCountDouble)

        var fans: [FanReading] = []
        for idx in 0..<count {
            let actual = safeRPM(readNumericKey("F\(idx)Ac") ?? 0)
            let minRPM = safeRPM(readNumericKey("F\(idx)Mn") ?? 0)
            let maxRPM = safeRPM(readNumericKey("F\(idx)Mx") ?? 6000)
            fans.append(FanReading(
                id: idx,
                name: count == 1 ? "ファン" : "ファン \(idx + 1)",
                currentRPM: actual,
                minRPM: minRPM,
                maxRPM: maxRPM
            ))
        }
        return fans
    }

    func readPower() -> SMCPowerReading {
        guard isOpen else { return SMCPowerReading() }
        let dcIn = sanitizeWatts(readNumericKey("PDTR"))
        let sysTotal = sanitizeWatts(readNumericKey("PSTR"))
        let batRail = sanitizeWatts(readNumericKey("PPBR"))
        return SMCPowerReading(
            dcInWatts: dcIn,
            systemTotalWatts: sysTotal,
            batteryRailWatts: batRail
        )
    }

    private func sanitizeWatts(_ value: Double?) -> Double? {
        guard let v = value, v.isFinite, v >= -500, v <= 500 else { return nil }
        return v
    }

    private func safeRPM(_ value: Double) -> Int {
        guard value.isFinite else { return 0 }
        let clamped = min(max(value, 0), 20_000)
        return Int(clamped.rounded())
    }

    private func fourCC(_ s: String) -> UInt32 {
        var result: UInt32 = 0
        for byte in s.utf8.prefix(4) {
            result = (result << 8) | UInt32(byte)
        }
        return result
    }

    private func readNumericKey(_ keyName: String) -> Double? {
        var input = SMCKeyData()
        var output = SMCKeyData()
        input.key = fourCC(keyName)
        input.data8 = 9 // kSMCGetKeyInfo (read-only)

        guard callSMC(&input, &output) else { return nil }

        let dataSize = output.keyInfo.dataSize
        let dataType = output.keyInfo.dataType
        guard dataSize > 0, dataSize <= 32 else { return nil }

        input.keyInfo.dataSize = dataSize
        input.data8 = 5 // kSMCReadKey (read-only)
        guard callSMC(&input, &output) else { return nil }

        let rawBytes: [UInt8] = withUnsafeBytes(of: output.bytes) { Array($0.prefix(Int(dataSize))) }

        switch dataType {
        case fourCC("ui8 "):
            guard !rawBytes.isEmpty else { return nil }
            return Double(rawBytes[0])
        case fourCC("ui16"):
            guard rawBytes.count >= 2 else { return nil }
            return Double((UInt16(rawBytes[0]) << 8) | UInt16(rawBytes[1]))
        case fourCC("fpe2"):
            guard rawBytes.count >= 2 else { return nil }
            let val = (UInt16(rawBytes[0]) << 8) | UInt16(rawBytes[1])
            return Double(val) / 4.0
        case fourCC("flt "):
            guard rawBytes.count >= 4 else { return nil }
            var bits: UInt32 = 0
            _ = withUnsafeMutableBytes(of: &bits) { dst in
                rawBytes.withUnsafeBytes { src in
                    memcpy(dst.baseAddress!, src.baseAddress!, 4)
                }
            }
            let decoded = Double(Float(bitPattern: bits))
            return decoded.isFinite ? decoded : nil
        default:
            return nil
        }
    }

    private func callSMC(_ input: inout SMCKeyData, _ output: inout SMCKeyData) -> Bool {
        let expectedSize = MemoryLayout<SMCKeyData>.size
        var outSize = expectedSize
        let kr = IOConnectCallStructMethod(
            connection,
            2, // kSMCHandleYPCEvent
            &input,
            expectedSize,
            &output,
            &outSize
        )
        return kr == KERN_SUCCESS && outSize == expectedSize && output.result == 0
    }
}
