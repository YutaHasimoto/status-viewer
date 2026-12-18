import Darwin
import Foundation

final class CPUMonitor {
    private var previousTicks: [(user: UInt32, system: UInt32, idle: UInt32, nice: UInt32)] = []
    private var history: [Double] = []
    private let maxHistory = 40

    func sample() -> CPUMetrics {
        var numCPUs: natural_t = 0
        var cpuInfo: processor_info_array_t?
        var numCPUInfo: mach_msg_type_number_t = 0

        let result = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &numCPUs,
            &cpuInfo,
            &numCPUInfo
        )

        guard result == KERN_SUCCESS, let info = cpuInfo else {
            return CPUMetrics(history: history)
        }

        defer {
            let size = vm_size_t(numCPUInfo) * vm_size_t(MemoryLayout<integer_t>.stride)
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info), size)
        }

        let coreCount = Int(numCPUs)
        guard coreCount > 0, Int(numCPUInfo) >= coreCount * Int(CPU_STATE_MAX) else {
            return CPUMetrics(history: history)
        }
        var currentTicks: [(user: UInt32, system: UInt32, idle: UInt32, nice: UInt32)] = []
        currentTicks.reserveCapacity(coreCount)

        for core in 0..<coreCount {
            let base = core * Int(CPU_STATE_MAX)
            let user = UInt32(bitPattern: info[base + Int(CPU_STATE_USER)])
            let system = UInt32(bitPattern: info[base + Int(CPU_STATE_SYSTEM)])
            let idle = UInt32(bitPattern: info[base + Int(CPU_STATE_IDLE)])
            let nice = UInt32(bitPattern: info[base + Int(CPU_STATE_NICE)])
            currentTicks.append((user, system, idle, nice))
        }

        defer { previousTicks = currentTicks }

        guard previousTicks.count == coreCount else {
            return CPUMetrics(perCoreUsage: Array(repeating: 0, count: coreCount), history: history)
        }

        var totalUserDelta: UInt64 = 0
        var totalSysDelta: UInt64 = 0
        var totalIdleDelta: UInt64 = 0
        var perCore: [Double] = []
        perCore.reserveCapacity(coreCount)

        for i in 0..<coreCount {
            let du = UInt64(currentTicks[i].user &- previousTicks[i].user)
            let ds = UInt64(currentTicks[i].system &- previousTicks[i].system)
            let di = UInt64(currentTicks[i].idle &- previousTicks[i].idle)
            let dn = UInt64(currentTicks[i].nice &- previousTicks[i].nice)

            let active = du + ds + dn
            let total = active + di
            let corePct = total > 0 ? (Double(active) / Double(total) * 100.0) : 0.0
            perCore.append(min(100, max(0, corePct)))

            totalUserDelta += du + dn
            totalSysDelta += ds
            totalIdleDelta += di
        }

        let grandTotal = totalUserDelta + totalSysDelta + totalIdleDelta
        let userPct = grandTotal > 0 ? Double(totalUserDelta) / Double(grandTotal) * 100.0 : 0
        let sysPct = grandTotal > 0 ? Double(totalSysDelta) / Double(grandTotal) * 100.0 : 0
        let idlePct = grandTotal > 0 ? Double(totalIdleDelta) / Double(grandTotal) * 100.0 : 100
        let totalPct = min(100, max(0, userPct + sysPct))

        history.append(totalPct)
        if history.count > maxHistory {
            history.removeFirst(history.count - maxHistory)
        }

        return CPUMetrics(
            totalUsage: totalPct,
            userUsage: userPct,
            systemUsage: sysPct,
            idleUsage: idlePct,
            perCoreUsage: perCore,
            history: history
        )
    }
}
