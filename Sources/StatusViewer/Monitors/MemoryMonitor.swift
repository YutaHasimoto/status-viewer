import Darwin
import Foundation

final class MemoryMonitor {
    private var history: [Double] = []
    private let maxHistory = 40

    func sample() -> MemoryMetrics {
        var totalMem: UInt64 = 0
        var size = MemoryLayout<UInt64>.size
        sysctlbyname("hw.memsize", &totalMem, &size, nil, 0)

        var vmStats = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let kr = withUnsafeMutablePointer(to: &vmStats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPtr, &count)
            }
        }

        var metrics = MemoryMetrics(totalBytes: totalMem)

        if kr == KERN_SUCCESS {
            var vmPageSize: vm_size_t = 0
            host_page_size(mach_host_self(), &vmPageSize)
            let pageSize = UInt64(vmPageSize > 0 ? vmPageSize : vm_size_t(getpagesize()))
            let active = UInt64(vmStats.active_count) * pageSize
            let wired = UInt64(vmStats.wire_count) * pageSize
            let compressed = UInt64(vmStats.compressor_page_count) * pageSize
            let internalMem = UInt64(vmStats.internal_page_count) * pageSize
            let purgeable = UInt64(vmStats.purgeable_count) * pageSize
            let external = UInt64(vmStats.external_page_count) * pageSize
            let free = UInt64(vmStats.free_count) * pageSize

            let appMemory = internalMem > purgeable ? (internalMem - purgeable) : 0
            let used = min(totalMem, appMemory + wired + compressed)
            let cached = external + purgeable

            metrics.usedBytes = used
            metrics.activeBytes = active
            metrics.wiredBytes = wired
            metrics.compressedBytes = compressed
            metrics.cachedBytes = cached
            metrics.freeBytes = free
        }

        // Swap usage
        var swap = xsw_usage()
        var swapSize = MemoryLayout<xsw_usage>.size
        if sysctlbyname("vm.swapusage", &swap, &swapSize, nil, 0) == 0 {
            metrics.swapUsedBytes = swap.xsu_used
            metrics.swapTotalBytes = swap.xsu_total
        }

        // Memory pressure level (1 = normal, 2 = warn, 4 = critical)
        var pressureRaw: Int32 = 1
        var pressureSize = MemoryLayout<Int32>.size
        if sysctlbyname("kern.memorystatus_vm_pressure_level", &pressureRaw, &pressureSize, nil, 0) == 0 {
            switch pressureRaw {
            case 4...: metrics.pressure = .critical
            case 2, 3: metrics.pressure = .warning
            default: metrics.pressure = .normal
            }
        } else {
            if metrics.usagePercent >= 90 {
                metrics.pressure = .critical
            } else if metrics.usagePercent >= 75 {
                metrics.pressure = .warning
            } else {
                metrics.pressure = .normal
            }
        }

        history.append(metrics.usagePercent)
        if history.count > maxHistory {
            history.removeFirst(history.count - maxHistory)
        }
        metrics.history = history

        return metrics
    }
}
