import Foundation
import IOKit

final class GPUMonitor {
    private var history: [Double] = []
    private let maxHistory = 40

    func sample() -> GPUMetrics {
        var iterator: io_iterator_t = 0
        guard let matching = IOServiceMatching("IOAccelerator") else {
            return GPUMetrics(history: history)
        }
        let kr = IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator)
        guard kr == KERN_SUCCESS else {
            return GPUMetrics(history: history)
        }
        defer { IOObjectRelease(iterator) }

        var bestDeviceUtil: Double = 0
        var bestRendererUtil: Double = 0
        var bestTilerUtil: Double = 0
        var inUseMem: UInt64 = 0
        var allocMem: UInt64 = 0
        var found = false

        var service = IOIteratorNext(iterator)
        while service != 0 {
            defer {
                IOObjectRelease(service)
                service = IOIteratorNext(iterator)
            }

            var propsRef: Unmanaged<CFMutableDictionary>?
            guard IORegistryEntryCreateCFProperties(service, &propsRef, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                  let props = propsRef?.takeRetainedValue() as? [String: Any],
                  let perf = props["PerformanceStatistics"] as? [String: Any] else {
                continue
            }

            let deviceUtil = doubleValue(perf["Device Utilization %"])
                ?? doubleValue(perf["GPU Activity(%)"])
                ?? 0
            let rendererUtil = doubleValue(perf["Renderer Utilization %"]) ?? 0
            let tilerUtil = doubleValue(perf["Tiler Utilization %"]) ?? 0
            let inUse = uint64Value(perf["In use system memory"])
                ?? uint64Value(perf["In use system memory (driver)"])
                ?? uint64Value(perf["vramUsedBytes"])
                ?? 0
            let alloc = uint64Value(perf["Alloc system memory"]) ?? 0

            found = true
            if deviceUtil >= bestDeviceUtil {
                bestDeviceUtil = deviceUtil
                bestRendererUtil = rendererUtil
                bestTilerUtil = tilerUtil
            }
            inUseMem = max(inUseMem, inUse)
            allocMem = max(allocMem, alloc)
        }

        if found {
            history.append(bestDeviceUtil)
            if history.count > maxHistory {
                history.removeFirst(history.count - maxHistory)
            }
        }

        return GPUMetrics(
            available: found,
            deviceUtilization: bestDeviceUtil,
            rendererUtilization: bestRendererUtil,
            tilerUtilization: bestTilerUtil,
            inUseMemoryBytes: inUseMem,
            allocatedMemoryBytes: allocMem,
            history: history
        )
    }

    private func doubleValue(_ any: Any?) -> Double? {
        if let n = any as? NSNumber { return n.doubleValue }
        if let d = any as? Double { return d }
        if let i = any as? Int { return Double(i) }
        return nil
    }

    private func uint64Value(_ any: Any?) -> UInt64? {
        if let n = any as? NSNumber { return n.uint64Value }
        if let u = any as? UInt64 { return u }
        if let i = any as? Int { return UInt64(max(0, i)) }
        return nil
    }
}
