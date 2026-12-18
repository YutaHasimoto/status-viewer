import CoreFoundation
import Darwin
import Foundation
import IOKit

// MARK: - Read-only AppleSMC Client (no admin privileges required)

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

private final class ReadOnlySMC {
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
        input.data8 = 9 // kSMCGetKeyInfo

        guard callSMC(&input, &output) else { return nil }

        let dataSize = output.keyInfo.dataSize
        let dataType = output.keyInfo.dataType
        guard dataSize > 0, dataSize <= 32 else { return nil }

        input.keyInfo.dataSize = dataSize
        input.data8 = 5 // kSMCReadKey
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

// MARK: - Read-only Apple Silicon IOHID Temperature Reader

private final class HIDTemperatureReader {
    private typealias CreateClientFn = @convention(c) (CFAllocator?) -> Unmanaged<CFTypeRef>?
    private typealias SetMatchingFn = @convention(c) (CFTypeRef, CFDictionary) -> Void
    private typealias CopyServicesFn = @convention(c) (CFTypeRef) -> Unmanaged<CFArray>?
    private typealias CopyPropertyFn = @convention(c) (CFTypeRef, CFString) -> Unmanaged<CFTypeRef>?
    private typealias CopyEventFn = @convention(c) (CFTypeRef, Int64, Int32, Int64) -> Unmanaged<CFTypeRef>?
    private typealias GetFloatValueFn = @convention(c) (CFTypeRef, UInt32) -> Double

    private var handle: UnsafeMutableRawPointer?
    private var client: CFTypeRef?
    private var copyServices: CopyServicesFn?
    private var copyProperty: CopyPropertyFn?
    private var copyEvent: CopyEventFn?
    private var getFloatValue: GetFloatValueFn?

    init() {
        guard let h = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY | RTLD_LOCAL) else {
            return
        }

        guard let pCreate = dlsym(h, "IOHIDEventSystemClientCreate"),
              let pSetMatching = dlsym(h, "IOHIDEventSystemClientSetMatching"),
              let pCopyServices = dlsym(h, "IOHIDEventSystemClientCopyServices"),
              let pCopyProperty = dlsym(h, "IOHIDServiceClientCopyProperty"),
              let pCopyEvent = dlsym(h, "IOHIDServiceClientCopyEvent"),
              let pGetFloat = dlsym(h, "IOHIDEventGetFloatValue") else {
            dlclose(h)
            return
        }

        let createFn = unsafeBitCast(pCreate, to: CreateClientFn.self)
        let setMatchingFn = unsafeBitCast(pSetMatching, to: SetMatchingFn.self)
        let copyServicesFn = unsafeBitCast(pCopyServices, to: CopyServicesFn.self)
        let copyPropertyFn = unsafeBitCast(pCopyProperty, to: CopyPropertyFn.self)
        let copyEventFn = unsafeBitCast(pCopyEvent, to: CopyEventFn.self)
        let getFloatFn = unsafeBitCast(pGetFloat, to: GetFloatValueFn.self)

        guard let c = createFn(kCFAllocatorDefault)?.takeRetainedValue() else {
            dlclose(h)
            return
        }
        let matching: CFDictionary = [
            "PrimaryUsagePage": 0xff00,
            "PrimaryUsage": 5
        ] as CFDictionary
        setMatchingFn(c, matching)

        handle = h
        copyServices = copyServicesFn
        copyProperty = copyPropertyFn
        copyEvent = copyEventFn
        getFloatValue = getFloatFn
        client = c
    }

    deinit {
        client = nil
        if let h = handle {
            dlclose(h)
        }
    }

    func readTemperatures() -> [TemperatureReading] {
        guard let client,
              let copyServices,
              let copyProperty,
              let copyEvent,
              let getFloatValue else {
            return []
        }

        guard let servicesArray = copyServices(client)?.takeRetainedValue() else {
            return []
        }

        let count = CFArrayGetCount(servicesArray)
        var grouped: [String: [Double]] = [:]

        for i in 0..<count {
            guard let rawPtr = CFArrayGetValueAtIndex(servicesArray, i) else { continue }
            let service = Unmanaged<CFTypeRef>.fromOpaque(rawPtr).takeUnretainedValue()

            guard let event = copyEvent(service, 15, 0, 0)?.takeRetainedValue() else {
                continue
            }
            let temp = getFloatValue(event, 15 << 16)
            guard temp.isFinite, temp > 5.0, temp < 125.0 else { continue }

            let name: String
            if let prop = copyProperty(service, "Product" as CFString)?.takeRetainedValue() as? String,
               !prop.isEmpty {
                name = friendlySensorName(prop)
            } else {
                name = "Sensor \(i)"
            }
            grouped[name, default: []].append(temp)
        }

        return grouped.map { key, values in
            let avg = values.reduce(0, +) / Double(values.count)
            return TemperatureReading(id: key, name: key, celsius: avg)
        }
        .sorted { $0.celsius > $1.celsius }
    }

    private func friendlySensorName(_ raw: String) -> String {
        let lower = raw.lowercased()
        if lower.contains("pmu tdie") || lower.contains("soc mtr") {
            return "SoC ダイ"
        } else if lower.contains("pmu tdev") {
            return "PMU 周辺"
        } else if lower.contains("gas gauge") || lower.contains("battery") {
            return "バッテリー"
        } else if lower.contains("nand") || lower.contains("ssd") {
            return "SSD / NAND"
        } else if lower.contains("gpu") {
            return "GPU"
        } else if lower.contains("cpu") {
            return "CPU"
        }
        return raw
    }
}

// MARK: - SensorMonitor

final class SensorMonitor {
    private let smc = ReadOnlySMC()
    private let hidTemps = HIDTemperatureReader()

    func sample() -> SensorMetrics {
        let thermal: ThermalLevel
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: thermal = .nominal
        case .fair: thermal = .fair
        case .serious: thermal = .serious
        case .critical: thermal = .critical
        @unknown default: thermal = .nominal
        }

        let temps = hidTemps.readTemperatures()
        let fans = smc.readFans()

        return SensorMetrics(
            thermalLevel: thermal,
            temperatures: temps,
            fans: fans
        )
    }
}
