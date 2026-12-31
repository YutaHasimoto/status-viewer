import Foundation

// MARK: - Module Enumeration

enum MetricModule: String, CaseIterable, Identifiable, Codable, Sendable {
    case cpu
    case gpu
    case memory
    case network
    case disk
    case sensors
    case battery
    case processes
    case system
    case bluetooth

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .cpu: return "CPU"
        case .memory: return "メモリ"
        case .gpu: return "GPU"
        case .network: return "ネットワーク"
        case .disk: return "ディスク"
        case .sensors: return "温度 / サーマル / ファン"
        case .battery: return "バッテリー"
        case .processes: return "トッププロセス"
        case .system: return "システム / ロード"
        case .bluetooth: return "Bluetooth バッテリー"
        }
    }

    var shortLabel: String {
        switch self {
        case .cpu: return "CPU"
        case .memory: return "RAM"
        case .gpu: return "GPU"
        case .network: return "NET"
        case .disk: return "DSK"
        case .sensors: return "TMP"
        case .battery: return "BAT"
        case .processes: return "PRC"
        case .system: return "LD"
        case .bluetooth: return "BT"
        }
    }

    var symbolName: String {
        switch self {
        case .cpu: return "cpu"
        case .memory: return "memorychip"
        case .gpu: return "gamecontroller"
        case .network: return "network"
        case .disk: return "internaldrive"
        case .sensors: return "thermometer.medium"
        case .battery: return "battery.75percent"
        case .processes: return "list.bullet.rectangle"
        case .system: return "gauge.with.dots.needle.33percent"
        case .bluetooth: return "airpodspro"
        }
    }

    /// Whether this module can also be shown as a compact indicator directly in the menu bar.
    var supportsMenuBar: Bool {
        switch self {
        case .cpu, .memory, .gpu, .network, .disk, .sensors, .battery, .system:
            return true
        case .processes, .bluetooth:
            return false
        }
    }
}

enum MenuBarStyle: String, CaseIterable, Identifiable, Codable, Sendable {
    case stacked
    case compactText
    case iconAndText
    case miniBars

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .stacked: return "2段表示"
        case .compactText: return "1行テキスト"
        case .iconAndText: return "アイコン"
        case .miniBars: return "ミニバー"
        }
    }
}

// MARK: - Metric Snapshots

struct CPUMetrics: Sendable {
    var totalUsage: Double = 0          // 0...100
    var userUsage: Double = 0           // 0...100
    var systemUsage: Double = 0         // 0...100
    var idleUsage: Double = 100         // 0...100
    var perCoreUsage: [Double] = []     // 0...100 per logical core
    var history: [Double] = []          // 0...100
}

enum MemoryPressureLevel: String, Sendable {
    case normal = "正常"
    case warning = "注意"
    case critical = "逼迫"
}

struct MemoryMetrics: Sendable {
    var totalBytes: UInt64 = 0
    var usedBytes: UInt64 = 0
    var activeBytes: UInt64 = 0
    var wiredBytes: UInt64 = 0
    var compressedBytes: UInt64 = 0
    var cachedBytes: UInt64 = 0
    var freeBytes: UInt64 = 0
    var swapUsedBytes: UInt64 = 0
    var swapTotalBytes: UInt64 = 0
    var pressure: MemoryPressureLevel = .normal
    var history: [Double] = []          // 0...100

    var usagePercent: Double {
        guard totalBytes > 0 else { return 0 }
        return min(100, max(0, Double(usedBytes) / Double(totalBytes) * 100.0))
    }
}

struct GPUMetrics: Sendable {
    var available: Bool = false
    var deviceUtilization: Double = 0   // 0...100
    var rendererUtilization: Double = 0 // 0...100
    var tilerUtilization: Double = 0    // 0...100
    var inUseMemoryBytes: UInt64 = 0
    var allocatedMemoryBytes: UInt64 = 0
    var history: [Double] = []          // 0...100
}

struct NetworkMetrics: Sendable {
    var interfaceName: String = "—"
    var localIP: String = "—"
    var downloadBytesPerSec: Double = 0
    var uploadBytesPerSec: Double = 0
    var sessionDownloadBytes: UInt64 = 0
    var sessionUploadBytes: UInt64 = 0
    var downloadHistory: [Double] = []
    var uploadHistory: [Double] = []
}

struct VolumeInfo: Identifiable, Sendable {
    let id: String
    let name: String
    let mountPoint: String
    let totalBytes: UInt64
    let availableBytes: UInt64

    var usedBytes: UInt64 {
        totalBytes > availableBytes ? totalBytes - availableBytes : 0
    }

    var usagePercent: Double {
        guard totalBytes > 0 else { return 0 }
        return min(100, max(0, Double(usedBytes) / Double(totalBytes) * 100.0))
    }
}

struct DiskMetrics: Sendable {
    var volumes: [VolumeInfo] = []
    var readBytesPerSec: Double = 0
    var writeBytesPerSec: Double = 0
    var readHistory: [Double] = []
    var writeHistory: [Double] = []

    var rootVolume: VolumeInfo? {
        volumes.first(where: { $0.mountPoint == "/" }) ?? volumes.first
    }
}

struct TemperatureReading: Identifiable, Sendable {
    let id: String
    let name: String
    let celsius: Double
}

struct FanReading: Identifiable, Sendable {
    let id: Int
    let name: String
    let currentRPM: Int
    let minRPM: Int
    let maxRPM: Int

    var percent: Double {
        guard maxRPM > minRPM else { return 0 }
        return min(100, max(0, Double(currentRPM - minRPM) / Double(maxRPM - minRPM) * 100.0))
    }
}

enum ThermalLevel: String, Sendable {
    case nominal = "正常"
    case fair = "やや高め"
    case serious = "高温"
    case critical = "危険"
}

struct SensorMetrics: Sendable {
    var thermalLevel: ThermalLevel = .nominal
    var temperatures: [TemperatureReading] = []
    var fans: [FanReading] = []

    var primaryTemperature: Double? {
        guard !temperatures.isEmpty else { return nil }
        let socTemps = temperatures.filter {
            let n = $0.name.lowercased()
            return n.contains("soc") || n.contains("cpu") || n.contains("die") || n.contains("pmu tdie")
        }
        if !socTemps.isEmpty {
            return socTemps.map(\.celsius).reduce(0, +) / Double(socTemps.count)
        }
        return temperatures.map(\.celsius).max()
    }
}

struct BatteryMetrics: Sendable {
    var isPresent: Bool = false
    var percentage: Int = 0
    var isCharging: Bool = false
    var isPluggedIn: Bool = false
    var isCharged: Bool = false
    var timeRemainingMinutes: Int? = nil
    var healthPercent: Double? = nil
    var cycleCount: Int? = nil
    var temperatureCelsius: Double? = nil
    var inputPowerWatts: Double? = nil
    var systemLoadWatts: Double? = nil
    var outputPowerWatts: Double? = nil
    var chargingPowerWatts: Double? = nil
    var adapterWatts: Int? = nil
}

struct ProcessItem: Identifiable, Sendable {
    let id: Int32
    let name: String
    let cpuPercent: Double
    let memoryBytes: UInt64
}

struct ProcessMetrics: Sendable {
    var topByCPU: [ProcessItem] = []
    var topByMemory: [ProcessItem] = []
}

struct SystemInfoMetrics: Sendable {
    var loadAverage1m: Double = 0
    var loadAverage5m: Double = 0
    var loadAverage15m: Double = 0
    var uptimeSeconds: TimeInterval = 0
    var hardwareModel: String = ""
    var osVersion: String = ""
    var processorCount: Int = 0
}

struct BluetoothBatteryDevice: Identifiable, Sendable {
    let id: String
    let name: String
    let batteryPercent: Int
    let category: String
}

struct BluetoothMetrics: Sendable {
    var devices: [BluetoothBatteryDevice] = []
}

// MARK: - Formatting Helpers

enum ByteFormat {
    static func bytes(_ value: UInt64) -> String {
        let units = ["B", "KB", "MB", "GB", "TB"]
        var v = Double(value)
        var idx = 0
        while v >= 1024.0 && idx < units.count - 1 {
            v /= 1024.0
            idx += 1
        }
        if idx >= 3 {
            return String(format: "%.1f %@", v, units[idx])
        } else if idx >= 1 {
            return String(format: "%.0f %@", v, units[idx])
        }
        return "\(Int(v)) B"
    }

    static func rate(_ bytesPerSec: Double, compact: Bool = false) -> String {
        let units = compact ? ["B", "K", "M", "G"] : ["B/s", "KB/s", "MB/s", "GB/s"]
        var v = max(0, bytesPerSec)
        var idx = 0
        while v >= 1024.0 && idx < units.count - 1 {
            v /= 1024.0
            idx += 1
        }
        if compact {
            if idx == 0 {
                return String(format: "%.0f%@", v, units[idx])
            }
            return v >= 100 ? String(format: "%.0f%@", v, units[idx]) : String(format: "%.1f%@", v, units[idx])
        } else {
            if idx == 0 {
                return String(format: "%.0f %@", v, units[idx])
            }
            return v >= 100 ? String(format: "%.0f %@", v, units[idx]) : String(format: "%.1f %@", v, units[idx])
        }
    }

    static func menuBarRate(_ bytesPerSec: Double) -> String {
        let v = max(0, bytesPerSec)
        if v < 1024 {
            return v < 1 ? "0 KB/s" : "\(Int(v)) B/s"
        } else if v < 1024 * 1024 {
            return String(format: "%.0f KB/s", v / 1024.0)
        } else if v < 1024 * 1024 * 1024 {
            let mb = v / (1024.0 * 1024.0)
            return mb >= 100 ? String(format: "%.0f MB/s", mb) : String(format: "%.1f MB/s", mb)
        } else {
            return String(format: "%.1f GB/s", v / (1024.0 * 1024.0 * 1024.0))
        }
    }

    static func uptime(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, seconds))
        let days = total / 86400
        let hours = (total % 86400) / 3600
        let mins = (total % 3600) / 60
        if days > 0 {
            return "\(days)日 \(hours)時間 \(mins)分"
        } else if hours > 0 {
            return "\(hours)時間 \(mins)分"
        }
        return "\(mins)分"
    }
}
