import Darwin
import Foundation

final class ProcessMonitor {
    private var previousCPUTimeNs: [Int32: UInt64] = [:]
    private var previousTimestamp: CFAbsoluteTime?
    private let timebaseNumer: UInt64
    private let timebaseDenom: UInt64

    init() {
        var info = mach_timebase_info_data_t()
        mach_timebase_info(&info)
        self.timebaseNumer = UInt64(max(1, info.numer))
        self.timebaseDenom = UInt64(max(1, info.denom))
    }

    func sample(topCount: Int = 5) -> ProcessMetrics {
        let bufferBytes = proc_listpids(UInt32(PROC_ALL_PIDS), 0, nil, 0)
        guard bufferBytes > 0 else { return ProcessMetrics() }

        let pidCount = Int(bufferBytes) / MemoryLayout<pid_t>.size + 32
        var pids = [pid_t](repeating: 0, count: pidCount)
        let filledBytes = proc_listpids(UInt32(PROC_ALL_PIDS), 0, &pids, Int32(pidCount * MemoryLayout<pid_t>.size))
        guard filledBytes > 0 else { return ProcessMetrics() }

        let actualCount = min(pids.count, Int(filledBytes) / MemoryLayout<pid_t>.size)
        let now = CFAbsoluteTimeGetCurrent()
        let elapsedNs: Double? = previousTimestamp.map { max(0.05, now - $0) * 1_000_000_000.0 }

        var nextCPUTimes: [Int32: UInt64] = [:]
        nextCPUTimes.reserveCapacity(actualCount)

        var items: [ProcessItem] = []
        items.reserveCapacity(128)

        let taskInfoSize = Int32(MemoryLayout<proc_taskinfo>.size)
        var nameBuf = [CChar](repeating: 0, count: 256)

        for i in 0..<actualCount {
            let pid = pids[i]
            guard pid > 0 else { continue }

            var taskInfo = proc_taskinfo()
            let res = proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &taskInfo, taskInfoSize)
            guard res == taskInfoSize else { continue }

            let totalMachTime = taskInfo.pti_total_user &+ taskInfo.pti_total_system
            let cpuNs = (totalMachTime / timebaseDenom) &* timebaseNumer
            nextCPUTimes[pid] = cpuNs

            var cpuPct: Double = 0
            if let elapsedNs, let prevNs = previousCPUTimeNs[pid], cpuNs >= prevNs {
                let deltaNs = Double(cpuNs - prevNs)
                cpuPct = (deltaNs / elapsedNs) * 100.0
            }

            let nameLen = proc_name(pid, &nameBuf, UInt32(nameBuf.count - 1))
            let name: String
            if nameLen > 0 {
                let safeLen = min(Int(nameLen), nameBuf.count - 1)
                nameBuf[safeLen] = 0
                name = nameBuf.withUnsafeBufferPointer { buf in
                    String(cString: buf.baseAddress!)
                }
            } else {
                name = "PID \(pid)"
            }

            items.append(ProcessItem(
                id: pid,
                name: name,
                cpuPercent: cpuPct,
                memoryBytes: taskInfo.pti_resident_size
            ))
        }

        previousCPUTimeNs = nextCPUTimes
        previousTimestamp = now

        let topCPU = items
            .sorted { $0.cpuPercent > $1.cpuPercent }
            .prefix(topCount)
            .map { $0 }

        let topMem = items
            .sorted { $0.memoryBytes > $1.memoryBytes }
            .prefix(topCount)
            .map { $0 }

        return ProcessMetrics(topByCPU: topCPU, topByMemory: topMem)
    }
}
