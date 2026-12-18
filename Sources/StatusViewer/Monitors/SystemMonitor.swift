import Darwin
import Foundation

final class SystemMonitor {
    private let cachedModel: String
    private let cachedOSVersion: String
    private let processorCount: Int

    init() {
        self.cachedModel = Self.readSysctlString("hw.model") ?? "Mac"
        let v = ProcessInfo.processInfo.operatingSystemVersion
        self.cachedOSVersion = "macOS \(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
        self.processorCount = ProcessInfo.processInfo.processorCount
    }

    func sample() -> SystemInfoMetrics {
        var loads = [Double](repeating: 0, count: 3)
        getloadavg(&loads, 3)

        var bootTime = timeval()
        var size = MemoryLayout<timeval>.size
        var uptime: TimeInterval = ProcessInfo.processInfo.systemUptime
        if sysctlbyname("kern.boottime", &bootTime, &size, nil, 0) == 0, bootTime.tv_sec > 0 {
            let now = Date().timeIntervalSince1970
            uptime = max(0, now - Double(bootTime.tv_sec))
        }

        return SystemInfoMetrics(
            loadAverage1m: loads[0],
            loadAverage5m: loads[1],
            loadAverage15m: loads[2],
            uptimeSeconds: uptime,
            hardwareModel: cachedModel,
            osVersion: cachedOSVersion,
            processorCount: processorCount
        )
    }

    private static func readSysctlString(_ key: String) -> String? {
        var size: size_t = 0
        guard sysctlbyname(key, nil, &size, nil, 0) == 0, size > 0, size < 4096 else { return nil }
        var buf = [CChar](repeating: 0, count: size + 1)
        var readSize = size
        guard sysctlbyname(key, &buf, &readSize, nil, 0) == 0 else { return nil }
        buf[min(readSize, buf.count - 1)] = 0
        return buf.withUnsafeBufferPointer { ptr in
            String(cString: ptr.baseAddress!)
        }
    }
}
