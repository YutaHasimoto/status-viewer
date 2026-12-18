import SwiftUI

struct MenuBarLabelView: View {
    let engine: MetricsEngine
    let settings: SettingsStore

    private var activeModules: [MetricModule] {
        settings.moduleOrder.filter { $0.supportsMenuBar && settings.isShownInMenuBar($0) }
    }

    var body: some View {
        HStack(spacing: settings.menuBarStyle == .stacked ? 10 : 8) {
            if activeModules.isEmpty {
                Image(systemName: "gauge.with.dots.needle.33percent")
                    .font(.system(size: 13, weight: .medium))
            } else {
                ForEach(activeModules) { module in
                    itemView(for: module)
                }
            }
        }
        .padding(.horizontal, 6)
        .frame(height: 24)
        .fixedSize()
    }

    @ViewBuilder
    private func itemView(for module: MetricModule) -> some View {
        let info = displayInfo(for: module)

        switch settings.menuBarStyle {
        case .stacked:
            if module == .network {
                VStack(alignment: .leading, spacing: -2.5) {
                    HStack(spacing: 2) {
                        Text("↑")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.primary.opacity(0.85))
                            .frame(width: 9, alignment: .center)
                        Text(ByteFormat.menuBarRate(engine.network.uploadBytesPerSec))
                            .font(.system(size: 11.5, weight: .medium))
                            .monospacedDigit()
                            .lineLimit(1)
                            .frame(minWidth: 54, alignment: .trailing)
                    }
                    HStack(spacing: 2) {
                        Text("↓")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.primary.opacity(0.85))
                            .frame(width: 9, alignment: .center)
                        Text(ByteFormat.menuBarRate(engine.network.downloadBytesPerSec))
                            .font(.system(size: 11.5, weight: .medium))
                            .monospacedDigit()
                            .lineLimit(1)
                            .frame(minWidth: 54, alignment: .trailing)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: -4) {
                    Text(info.topLabel)
                        .font(.system(size: 9, weight: .regular))
                        .foregroundStyle(.primary.opacity(0.9))
                        .lineLimit(1)
                    HStack(alignment: .firstTextBaseline, spacing: 0.5) {
                        Text(info.stackedValue)
                            .font(.system(size: 14, weight: .semibold))
                            .monospacedDigit()
                            .lineLimit(1)
                        if let unit = info.stackedUnit {
                            Text(unit)
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(.primary.opacity(0.85))
                                .lineLimit(1)
                        }
                    }
                }
                .frame(minWidth: 34, alignment: .leading)
            }

        case .compactText:
            HStack(spacing: 3) {
                if !info.prefix.isEmpty {
                    Text(info.prefix)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                Text(info.value)
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
            }

        case .iconAndText:
            HStack(spacing: 4) {
                Image(systemName: module.symbolName)
                    .font(.system(size: 12, weight: .medium))
                Text(info.value)
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
            }

        case .miniBars:
            HStack(spacing: 4) {
                if let fraction = info.fraction {
                    MiniVerticalBar(fraction: fraction, color: info.barColor)
                } else {
                    Image(systemName: module.symbolName)
                        .font(.system(size: 11, weight: .medium))
                }
                Text(info.value)
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
            }
        }
    }

    private struct ItemDisplay {
        let topLabel: String
        let stackedValue: String
        let stackedUnit: String?
        let prefix: String
        let value: String
        let fraction: Double?
        let barColor: Color

        init(
            topLabel: String,
            stackedValue: String,
            stackedUnit: String? = nil,
            prefix: String,
            value: String,
            fraction: Double?,
            barColor: Color
        ) {
            self.topLabel = topLabel
            self.stackedValue = stackedValue
            self.stackedUnit = stackedUnit
            self.prefix = prefix
            self.value = value
            self.fraction = fraction
            self.barColor = barColor
        }
    }

    private func displayInfo(for module: MetricModule) -> ItemDisplay {
        switch module {
        case .cpu:
            let v = engine.cpu.totalUsage
            let number = String(format: "%.0f", v)
            return ItemDisplay(
                topLabel: "CPU",
                stackedValue: number,
                stackedUnit: "%",
                prefix: "CPU",
                value: String(format: "%2.0f%%", v),
                fraction: v / 100.0,
                barColor: v > 80 ? .red : (v > 50 ? .orange : .primary)
            )
        case .memory:
            let v = engine.memory.usagePercent
            let number = String(format: "%.0f", v)
            return ItemDisplay(
                topLabel: "RAM",
                stackedValue: number,
                stackedUnit: "%",
                prefix: "RAM",
                value: String(format: "%2.0f%%", v),
                fraction: v / 100.0,
                barColor: engine.memory.pressure == .critical ? .red : (engine.memory.pressure == .warning ? .orange : .primary)
            )
        case .gpu:
            let v = engine.gpu.deviceUtilization
            let number = engine.gpu.available ? String(format: "%.0f", v) : "—"
            return ItemDisplay(
                topLabel: "GPU",
                stackedValue: number,
                stackedUnit: engine.gpu.available ? "%" : nil,
                prefix: "GPU",
                value: engine.gpu.available ? String(format: "%2.0f%%", v) : "—",
                fraction: engine.gpu.available ? (v / 100.0) : nil,
                barColor: .purple
            )
        case .network:
            let down = ByteFormat.rate(engine.network.downloadBytesPerSec, compact: true)
            let up = ByteFormat.rate(engine.network.uploadBytesPerSec, compact: true)
            return ItemDisplay(
                topLabel: "NET",
                stackedValue: "↓\(down)",
                prefix: "",
                value: "↓\(down) ↑\(up)",
                fraction: nil,
                barColor: .blue
            )
        case .disk:
            if let root = engine.disk.rootVolume {
                let freeGB = Double(root.availableBytes) / 1_000_000_000.0
                let number = freeGB >= 10
                    ? String(format: "%.0f", freeGB)
                    : String(format: "%.1f", freeGB)
                return ItemDisplay(
                    topLabel: "SSD",
                    stackedValue: number,
                    stackedUnit: "GB",
                    prefix: "SSD",
                    value: "\(number)GB",
                    fraction: root.usagePercent / 100.0,
                    barColor: root.usagePercent > 90 ? .red : .primary
                )
            }
            return ItemDisplay(topLabel: "SSD", stackedValue: "—", prefix: "SSD", value: "—", fraction: nil, barColor: .primary)
        case .sensors:
            if let temp = engine.sensors.primaryTemperature {
                let number = String(format: "%.0f", temp)
                return ItemDisplay(
                    topLabel: "TEMP",
                    stackedValue: number,
                    stackedUnit: "°C",
                    prefix: "",
                    value: "\(number)°C",
                    fraction: min(1.0, max(0, (temp - 25.0) / 75.0)),
                    barColor: temp > 80 ? .red : (temp > 65 ? .orange : .primary)
                )
            }
            return ItemDisplay(
                topLabel: "TEMP",
                stackedValue: settings.l10n.thermalName(engine.sensors.thermalLevel),
                prefix: "THM",
                value: settings.l10n.thermalName(engine.sensors.thermalLevel),
                fraction: nil,
                barColor: .primary
            )
        case .battery:
            if engine.battery.isPresent {
                let bolt = engine.battery.isCharging ? "⚡" : ""
                let number = "\(bolt)\(engine.battery.percentage)"
                return ItemDisplay(
                    topLabel: "BAT",
                    stackedValue: number,
                    stackedUnit: "%",
                    prefix: "BAT",
                    value: "\(number)%",
                    fraction: Double(engine.battery.percentage) / 100.0,
                    barColor: engine.battery.percentage <= 20 ? .red : .green
                )
            }
            return ItemDisplay(topLabel: "BAT", stackedValue: "AC", prefix: "BAT", value: "AC", fraction: nil, barColor: .primary)
        case .system:
            let formatted = String(format: "%.2f", engine.system.loadAverage1m)
            return ItemDisplay(
                topLabel: "LOAD",
                stackedValue: formatted,
                prefix: "LD",
                value: formatted,
                fraction: nil,
                barColor: .primary
            )
        case .processes, .bluetooth:
            return ItemDisplay(topLabel: "", stackedValue: "", prefix: "", value: "", fraction: nil, barColor: .primary)
        }
    }
}
