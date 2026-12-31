import SwiftUI

struct DashboardView: View {
    let engine: MetricsEngine
    let settings: SettingsStore
    @State private var processSortMode: Int = 0 // 0 = CPU, 1 = Memory

    private var l10n: L10n { settings.l10n }

    private var enabledModules: [MetricModule] {
        settings.moduleOrder.filter { settings.isShownInPopover($0) }
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                if enabledModules.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 24))
                            .foregroundStyle(.secondary)
                        Text(l10n.emptyDashboardTitle)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Text(l10n.emptyDashboardSubtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.tertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 48)
                } else {
                    ForEach(enabledModules) { module in
                        cardView(for: module)
                    }
                }
            }
            .padding(12)
        }
    }

    @ViewBuilder
    private func cardView(for module: MetricModule) -> some View {
        switch module {
        case .cpu: cpuCard
        case .memory: memoryCard
        case .gpu: gpuCard
        case .network: networkCard
        case .disk: diskCard
        case .sensors: sensorsCard
        case .battery: batteryCard
        case .processes: processesCard
        case .system: systemCard
        case .bluetooth: bluetoothCard
        }
    }

    // MARK: - CPU

    private var cpuCard: some View {
        MetricCardView(
            title: "CPU",
            symbol: "cpu",
            primaryValue: String(format: "%.1f%%", engine.cpu.totalUsage),
            accentColor: .blue
        ) {
            SparklineView(values: engine.cpu.history, maxValue: 100, color: .blue)
                .frame(height: 32)

            HStack(spacing: 12) {
                statPill(label: l10n.cpuUser, value: String(format: "%.1f%%", engine.cpu.userUsage))
                statPill(label: l10n.cpuSystem, value: String(format: "%.1f%%", engine.cpu.systemUsage))
                statPill(label: l10n.cpuIdle, value: String(format: "%.1f%%", engine.cpu.idleUsage))
            }

            if !engine.cpu.perCoreUsage.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(l10n.cpuPerCore(engine.cpu.perCoreUsage.count))
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                    HStack(alignment: .bottom, spacing: 3) {
                        ForEach(Array(engine.cpu.perCoreUsage.enumerated()), id: \.offset) { _, usage in
                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(Color.secondary.opacity(0.16))
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(usage > 80 ? Color.red : (usage > 50 ? Color.orange : Color.blue))
                                    .frame(height: max(2, 22 * CGFloat(min(1, usage / 100.0))))
                            }
                            .frame(height: 22)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Memory

    private var memoryCard: some View {
        let mem = engine.memory
        let pressureColor: Color = {
            switch mem.pressure {
            case .normal: return .green
            case .warning: return .orange
            case .critical: return .red
            }
        }()

        return MetricCardView(
            title: l10n.moduleName(.memory),
            symbol: "memorychip",
            primaryValue: "\(ByteFormat.bytes(mem.usedBytes)) / \(ByteFormat.bytes(mem.totalBytes)) (\(String(format: "%.0f%%", mem.usagePercent)))",
            accentColor: .teal
        ) {
            SparklineView(values: mem.history, maxValue: 100, color: .teal)
                .frame(height: 28)

            HStack {
                Text(l10n.memoryPressure)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(l10n.pressureName(mem.pressure))
                    .font(.system(size: 10, weight: .semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(pressureColor.opacity(0.18), in: Capsule())
                    .foregroundStyle(pressureColor)
            }

            KeyValueRow(label: l10n.memoryWired, value: ByteFormat.bytes(mem.wiredBytes))
            KeyValueRow(label: l10n.memoryCompressed, value: ByteFormat.bytes(mem.compressedBytes))
            KeyValueRow(label: l10n.memoryCached, value: ByteFormat.bytes(mem.cachedBytes))
            KeyValueRow(label: l10n.memorySwap, value: "\(ByteFormat.bytes(mem.swapUsedBytes)) / \(ByteFormat.bytes(mem.swapTotalBytes))")
        }
    }

    // MARK: - GPU

    private var gpuCard: some View {
        let gpu = engine.gpu
        return MetricCardView(
            title: "GPU",
            symbol: "gamecontroller",
            primaryValue: gpu.available ? String(format: "%.0f%%", gpu.deviceUtilization) : l10n.unavailable,
            accentColor: .purple
        ) {
            if gpu.available {
                SparklineView(values: gpu.history, maxValue: 100, color: .purple)
                    .frame(height: 28)
                HStack(spacing: 12) {
                    statPill(label: "Renderer", value: String(format: "%.0f%%", gpu.rendererUtilization))
                    statPill(label: "Tiler", value: String(format: "%.0f%%", gpu.tilerUtilization))
                }
                if gpu.inUseMemoryBytes > 0 || gpu.allocatedMemoryBytes > 0 {
                    KeyValueRow(label: l10n.gpuInUseMem, value: ByteFormat.bytes(gpu.inUseMemoryBytes))
                    KeyValueRow(label: l10n.gpuAllocMem, value: ByteFormat.bytes(gpu.allocatedMemoryBytes))
                }
            } else {
                Text(l10n.gpuUnavailableNote)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Network

    private var networkCard: some View {
        let net = engine.network
        return MetricCardView(
            title: l10n.moduleName(.network),
            symbol: "network",
            primaryValue: "↓ \(ByteFormat.rate(net.downloadBytesPerSec))  ↑ \(ByteFormat.rate(net.uploadBytesPerSec))",
            accentColor: .cyan
        ) {
            ZStack {
                SparklineView(values: net.downloadHistory, maxValue: nil, color: .cyan)
                SparklineView(values: net.uploadHistory, maxValue: nil, color: .orange)
            }
            .frame(height: 28)

            KeyValueRow(label: l10n.netInterfaceIP, value: "\(net.interfaceName)  (\(net.localIP))")
            KeyValueRow(label: l10n.netSessionDown, value: ByteFormat.bytes(net.sessionDownloadBytes))
            KeyValueRow(label: l10n.netSessionUp, value: ByteFormat.bytes(net.sessionUploadBytes))
        }
    }

    // MARK: - Disk

    private var diskCard: some View {
        let dsk = engine.disk
        let headerText: String = {
            if let root = dsk.rootVolume {
                return l10n.diskFree(ByteFormat.bytes(root.availableBytes))
            }
            return "—"
        }()

        return MetricCardView(
            title: l10n.moduleName(.disk),
            symbol: "internaldrive",
            primaryValue: headerText,
            accentColor: .indigo
        ) {
            HStack(spacing: 12) {
                statPill(label: l10n.diskRead, value: ByteFormat.rate(dsk.readBytesPerSec))
                statPill(label: l10n.diskWrite, value: ByteFormat.rate(dsk.writeBytesPerSec))
            }

            ForEach(dsk.volumes) { vol in
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(vol.name)
                            .font(.system(size: 11, weight: .medium))
                            .lineLimit(1)
                        Spacer()
                        Text("\(ByteFormat.bytes(vol.usedBytes)) / \(ByteFormat.bytes(vol.totalBytes)) (\(String(format: "%.0f%%", vol.usagePercent)))")
                            .font(.system(size: 10.5, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    UsageBarView(
                        fraction: vol.usagePercent / 100.0,
                        color: vol.usagePercent > 90 ? .red : .indigo
                    )
                }
            }
        }
    }

    // MARK: - Sensors / Thermal / Fans

    private var sensorsCard: some View {
        let s = engine.sensors
        let primaryText: String = {
            if let t = s.primaryTemperature {
                return String(format: "%.1f°C (%@)", t, l10n.thermalName(s.thermalLevel))
            }
            return l10n.thermalPrefix(s.thermalLevel)
        }()

        let thermalColor: Color = {
            switch s.thermalLevel {
            case .nominal: return .green
            case .fair: return .yellow
            case .serious: return .orange
            case .critical: return .red
            }
        }()

        return MetricCardView(
            title: l10n.moduleName(.sensors),
            symbol: "thermometer.medium",
            primaryValue: primaryText,
            accentColor: .orange
        ) {
            HStack {
                Text(l10n.thermalState)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(l10n.thermalName(s.thermalLevel))
                    .font(.system(size: 10, weight: .semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(thermalColor.opacity(0.18), in: Capsule())
                    .foregroundStyle(thermalColor)
            }

            if !s.temperatures.isEmpty {
                ForEach(s.temperatures.prefix(6)) { reading in
                    KeyValueRow(
                        label: reading.name,
                        value: String(format: "%.1f°C", reading.celsius),
                        valueColor: reading.celsius > 80 ? .red : .secondary
                    )
                }
            } else {
                Text(l10n.noHIDSensorsNote)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
            }

            if !s.fans.isEmpty {
                Divider().opacity(0.4)
                ForEach(s.fans) { fan in
                    VStack(alignment: .leading, spacing: 3) {
                        KeyValueRow(label: fan.name, value: "\(fan.currentRPM) RPM")
                        UsageBarView(fraction: fan.percent / 100.0, color: .orange, height: 4)
                    }
                }
            } else {
                KeyValueRow(label: l10n.fanLabel, value: l10n.fanUnavailable)
            }
        }
    }

    // MARK: - Battery

    private var batteryCard: some View {
        let bat = engine.battery
        let isDrainingOnAC: Bool = {
            guard bat.isPluggedIn, let inW = bat.inputPowerWatts, let loadW = bat.systemLoadWatts else {
                return false
            }
            return (loadW - inW) > 1.0
        }()
        let header: String = {
            guard bat.isPresent else { return l10n.acPower }
            let state: String
            if bat.isCharged {
                state = l10n.batteryCharged
            } else if isDrainingOnAC {
                state = l10n.batteryACDraining
            } else if bat.isCharging {
                state = l10n.batteryCharging
            } else if bat.isPluggedIn {
                state = l10n.batteryACConnected
            } else {
                state = l10n.batteryOnBattery
            }
            return "\(bat.percentage)% (\(state))"
        }()

        return MetricCardView(
            title: l10n.moduleName(.battery),
            symbol: (bat.isCharging && !isDrainingOnAC) ? "battery.100percent.bolt" : "battery.75percent",
            primaryValue: header,
            accentColor: isDrainingOnAC ? .orange : .green
        ) {
            if bat.isPresent {
                UsageBarView(
                    fraction: Double(bat.percentage) / 100.0,
                    color: bat.percentage <= 20 ? .red : .green
                )

                if let mins = bat.timeRemainingMinutes {
                    KeyValueRow(label: l10n.batteryRemaining, value: l10n.remainingTime(minutes: mins))
                }
                if let health = bat.healthPercent {
                    KeyValueRow(label: l10n.batteryHealth, value: String(format: "%.1f%%", health))
                }
                if let cycles = bat.cycleCount {
                    KeyValueRow(label: l10n.batteryCycles, value: l10n.cycleCountValue(cycles))
                }
                if let inputW = bat.inputPowerWatts {
                    KeyValueRow(
                        label: l10n.batteryInputPower,
                        value: String(format: "%.1f W", inputW),
                        valueColor: inputW > 0.5 ? .green : .secondary
                    )
                }
                if let loadW = bat.systemLoadWatts {
                    KeyValueRow(
                        label: l10n.batterySystemLoad,
                        value: String(format: "%.1f W", loadW)
                    )
                }
                if let inputW = bat.inputPowerWatts, let loadW = bat.systemLoadWatts {
                    let balance = inputW - loadW
                    let formatted: String = {
                        if balance >= 0.05 { return String(format: "+%.1f W", balance) }
                        if balance <= -0.05 { return String(format: "%.1f W", balance) }
                        return "0.0 W"
                    }()
                    let color: Color = {
                        if balance >= 0.05 { return .green }
                        if balance <= -0.05 { return .orange }
                        return .secondary
                    }()
                    KeyValueRow(
                        label: l10n.batteryPowerBalance,
                        value: formatted,
                        valueColor: color
                    )
                }
                if let adapter = bat.adapterWatts {
                    KeyValueRow(label: l10n.batteryAdapter, value: "\(adapter) W")
                }
                if let temp = bat.temperatureCelsius {
                    KeyValueRow(label: l10n.batteryTemp, value: String(format: "%.1f°C", temp))
                }
            } else {
                Text(l10n.noInternalBattery)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Processes

    private var processesCard: some View {
        let list = processSortMode == 0 ? engine.processes.topByCPU : engine.processes.topByMemory
        return MetricCardView(
            title: l10n.topProcessesTitle,
            symbol: "list.bullet.rectangle",
            primaryValue: "Top \(list.count)",
            accentColor: .pink
        ) {
            Picker("", selection: $processSortMode) {
                Text(l10n.sortByCPU).tag(0)
                Text(l10n.sortByMemory).tag(1)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)

            if list.isEmpty {
                Text(l10n.sampling)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(list) { proc in
                    HStack(spacing: 6) {
                        Text(proc.name)
                            .font(.system(size: 11))
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Spacer()
                        Text(String(format: "%.1f%%", proc.cpuPercent))
                            .font(.system(size: 10.5, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(processSortMode == 0 ? .primary : .secondary)
                            .frame(width: 48, alignment: .trailing)
                        Text(ByteFormat.bytes(proc.memoryBytes))
                            .font(.system(size: 10.5, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(processSortMode == 1 ? .primary : .secondary)
                            .frame(width: 60, alignment: .trailing)
                    }
                }
            }
        }
    }

    // MARK: - System

    private var systemCard: some View {
        let sys = engine.system
        return MetricCardView(
            title: l10n.systemCardTitle,
            symbol: "gauge.with.dots.needle.33percent",
            primaryValue: String(format: "%.2f / %.2f / %.2f", sys.loadAverage1m, sys.loadAverage5m, sys.loadAverage15m),
            accentColor: .gray
        ) {
            KeyValueRow(label: l10n.uptimeLabel, value: l10n.uptime(sys.uptimeSeconds))
            KeyValueRow(label: l10n.modelLabel, value: "\(sys.hardwareModel) (\(l10n.coresText(sys.processorCount)))")
            KeyValueRow(label: "OS", value: sys.osVersion)
        }
    }

    // MARK: - Bluetooth

    private var bluetoothCard: some View {
        let devices = engine.bluetooth.devices
        return MetricCardView(
            title: l10n.moduleName(.bluetooth),
            symbol: "airpodspro",
            primaryValue: l10n.deviceCount(devices.count),
            accentColor: .blue
        ) {
            if devices.isEmpty {
                Text(l10n.noBluetoothDevices)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(devices) { dev in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Image(systemName: dev.category)
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .frame(width: 14)
                            Text(dev.name)
                                .font(.system(size: 11))
                                .lineLimit(1)
                            Spacer()
                            Text("\(dev.batteryPercent)%")
                                .font(.system(size: 11, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(dev.batteryPercent <= 20 ? .red : .secondary)
                        }
                        UsageBarView(
                            fraction: Double(dev.batteryPercent) / 100.0,
                            color: dev.batteryPercent <= 20 ? .red : .blue,
                            height: 4
                        )
                    }
                }
            }
        }
    }

    // MARK: - Helper

    private func statPill(label: String, value: String) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                .monospacedDigit()
        }
    }
}
