import Darwin
import Foundation

final class NetworkMonitor {
    private var previousInBytes: UInt64?
    private var previousOutBytes: UInt64?
    private var previousTimestamp: CFAbsoluteTime?
    private var sessionInBytes: UInt64 = 0
    private var sessionOutBytes: UInt64 = 0
    private var downHistory: [Double] = []
    private var upHistory: [Double] = []
    private let maxHistory = 40

    func sample() -> NetworkMetrics {
        var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPtr) == 0, let firstAddr = ifaddrPtr else {
            return NetworkMetrics(
                sessionDownloadBytes: sessionInBytes,
                sessionUploadBytes: sessionOutBytes,
                downloadHistory: downHistory,
                uploadHistory: upHistory
            )
        }
        defer { freeifaddrs(ifaddrPtr) }

        var totalIn: UInt64 = 0
        var totalOut: UInt64 = 0
        var activeInterface = "—"
        var localIP = "—"

        var ptr: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = ptr {
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isRunning = (flags & IFF_RUNNING) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0

            if isUp && isRunning && !isLoopback, let namePtr = current.pointee.ifa_name {
                let name = String(cString: namePtr)

                // Count physical/primary network interfaces (en*, utun* excluded to avoid double counting)
                if name.hasPrefix("en") {
                    if let addr = current.pointee.ifa_addr {
                        let family = addr.pointee.sa_family
                        if family == UInt8(AF_LINK), let dataPtr = current.pointee.ifa_data {
                            let data = dataPtr.assumingMemoryBound(to: if_data.self).pointee
                            totalIn &+= UInt64(data.ifi_ibytes)
                            totalOut &+= UInt64(data.ifi_obytes)
                        } else if family == UInt8(AF_INET),
                                  Int(addr.pointee.sa_len) >= MemoryLayout<sockaddr_in>.size {
                            var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                            let res = getnameinfo(
                                addr,
                                socklen_t(addr.pointee.sa_len),
                                &hostname,
                                socklen_t(hostname.count - 1),
                                nil,
                                0,
                                NI_NUMERICHOST
                            )
                            if res == 0 {
                                hostname[hostname.count - 1] = 0
                                let ip = hostname.withUnsafeBufferPointer { buf in
                                    String(cString: buf.baseAddress!)
                                }
                                if !ip.hasPrefix("169.254.") {
                                    if activeInterface == "—" || name == "en0" {
                                        activeInterface = name
                                        localIP = ip
                                    }
                                }
                            }
                        }
                    }
                }
            }
            ptr = current.pointee.ifa_next
        }

        let now = CFAbsoluteTimeGetCurrent()
        var downRate: Double = 0
        var upRate: Double = 0

        if let prevIn = previousInBytes,
           let prevOut = previousOutBytes,
           let prevTime = previousTimestamp {
            let dt = max(0.1, now - prevTime)
            let deltaIn = totalIn >= prevIn ? (totalIn - prevIn) : 0
            let deltaOut = totalOut >= prevOut ? (totalOut - prevOut) : 0

            downRate = Double(deltaIn) / dt
            upRate = Double(deltaOut) / dt
            sessionInBytes &+= deltaIn
            sessionOutBytes &+= deltaOut
        }

        previousInBytes = totalIn
        previousOutBytes = totalOut
        previousTimestamp = now

        downHistory.append(downRate)
        upHistory.append(upRate)
        if downHistory.count > maxHistory { downHistory.removeFirst(downHistory.count - maxHistory) }
        if upHistory.count > maxHistory { upHistory.removeFirst(upHistory.count - maxHistory) }

        return NetworkMetrics(
            interfaceName: activeInterface,
            localIP: localIP,
            downloadBytesPerSec: downRate,
            uploadBytesPerSec: upRate,
            sessionDownloadBytes: sessionInBytes,
            sessionUploadBytes: sessionOutBytes,
            downloadHistory: downHistory,
            uploadHistory: upHistory
        )
    }
}
