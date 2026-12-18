import Foundation
import IOKit

final class DiskMonitor {
    private var previousReadBytes: UInt64?
    private var previousWriteBytes: UInt64?
    private var previousTimestamp: CFAbsoluteTime?
    private var readHistory: [Double] = []
    private var writeHistory: [Double] = []
    private let maxHistory = 40

    func sample() -> DiskMetrics {
        let volumes = sampleVolumes()
        let (totalRead, totalWrite) = sampleIOBytes()
        let now = CFAbsoluteTimeGetCurrent()

        var readRate: Double = 0
        var writeRate: Double = 0

        if let prevR = previousReadBytes,
           let prevW = previousWriteBytes,
           let prevT = previousTimestamp {
            let dt = max(0.1, now - prevT)
            let dr = totalRead >= prevR ? (totalRead - prevR) : 0
            let dw = totalWrite >= prevW ? (totalWrite - prevW) : 0
            readRate = Double(dr) / dt
            writeRate = Double(dw) / dt
        }

        previousReadBytes = totalRead
        previousWriteBytes = totalWrite
        previousTimestamp = now

        readHistory.append(readRate)
        writeHistory.append(writeRate)
        if readHistory.count > maxHistory { readHistory.removeFirst(readHistory.count - maxHistory) }
        if writeHistory.count > maxHistory { writeHistory.removeFirst(writeHistory.count - maxHistory) }

        return DiskMetrics(
            volumes: volumes,
            readBytesPerSec: readRate,
            writeBytesPerSec: writeRate,
            readHistory: readHistory,
            writeHistory: writeHistory
        )
    }

    private func sampleVolumes() -> [VolumeInfo] {
        let keys: [URLResourceKey] = [
            .volumeNameKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey,
            .volumeIsLocalKey
        ]

        guard let urls = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: keys,
            options: [.skipHiddenVolumes]
        ) else {
            return []
        }

        var result: [VolumeInfo] = []
        for url in urls {
            guard let values = try? url.resourceValues(forKeys: Set(keys)) else { continue }
            guard let total = values.volumeTotalCapacity, total > 0 else { continue }
            let available: Int64
            if let important = values.volumeAvailableCapacityForImportantUsage, important > 0 {
                available = important
            } else if let standard = values.volumeAvailableCapacity {
                available = Int64(standard)
            } else {
                available = 0
            }

            let name = values.volumeName ?? url.lastPathComponent
            result.append(VolumeInfo(
                id: url.path,
                name: name.isEmpty ? "Macintosh HD" : name,
                mountPoint: url.path,
                totalBytes: UInt64(max(0, total)),
                availableBytes: UInt64(max(0, available))
            ))
        }

        // Put root volume first
        result.sort { lhs, rhs in
            if lhs.mountPoint == "/" { return true }
            if rhs.mountPoint == "/" { return false }
            return lhs.name < rhs.name
        }
        return result
    }

    private func sampleIOBytes() -> (UInt64, UInt64) {
        var iterator: io_iterator_t = 0
        guard let matching = IOServiceMatching("IOBlockStorageDriver") else {
            return (0, 0)
        }
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return (0, 0)
        }
        defer { IOObjectRelease(iterator) }

        var totalRead: UInt64 = 0
        var totalWrite: UInt64 = 0

        var service = IOIteratorNext(iterator)
        while service != 0 {
            defer {
                IOObjectRelease(service)
                service = IOIteratorNext(iterator)
            }

            var propsRef: Unmanaged<CFMutableDictionary>?
            guard IORegistryEntryCreateCFProperties(service, &propsRef, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                  let props = propsRef?.takeRetainedValue() as? [String: Any],
                  let stats = props["Statistics"] as? [String: Any] else {
                continue
            }

            if let read = stats["Bytes (Read)"] as? NSNumber {
                totalRead &+= read.uint64Value
            }
            if let write = stats["Bytes (Write)"] as? NSNumber {
                totalWrite &+= write.uint64Value
            }
        }
        return (totalRead, totalWrite)
    }
}
