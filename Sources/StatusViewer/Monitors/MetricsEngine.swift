import Foundation
import Observation

@MainActor
@Observable
final class MetricsEngine {
    var cpu = CPUMetrics()
    var memory = MemoryMetrics()
    var gpu = GPUMetrics()
    var network = NetworkMetrics()
    var disk = DiskMetrics()
    var sensors = SensorMetrics()
    var battery = BatteryMetrics()
    var processes = ProcessMetrics()
    var system = SystemInfoMetrics()
    var bluetooth = BluetoothMetrics()

    private let cpuMonitor = CPUMonitor()
    private let memoryMonitor = MemoryMonitor()
    private let gpuMonitor = GPUMonitor()
    private let networkMonitor = NetworkMonitor()
    private let diskMonitor = DiskMonitor()
    private let sensorMonitor = SensorMonitor()
    private let batteryMonitor = BatteryMonitor()
    private let processMonitor = ProcessMonitor()
    private let systemMonitor = SystemMonitor()
    private let bluetoothMonitor = BluetoothMonitor()

    private var timer: Timer?
    private var tickCount: Int = 0
    private var currentInterval: Double = 2.0
    private weak var settings: SettingsStore?
    var onMetricsUpdated: (() -> Void)?

    func start(settings: SettingsStore) {
        self.settings = settings
        sampleAll(forceAll: true)
        reschedule(interval: settings.refreshInterval)
    }

    func reschedule(interval: Double) {
        let clamped = max(0.5, min(30.0, interval))
        currentInterval = clamped
        timer?.invalidate()
        let t = Timer(timeInterval: clamped, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.sampleAll(forceAll: false)
            }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func isNeeded(_ module: MetricModule, forceAll: Bool) -> Bool {
        if forceAll { return true }
        guard let settings else { return true }
        return settings.isShownInMenuBar(module) || settings.isShownInPopover(module)
    }

    func sampleAll(forceAll: Bool) {
        tickCount += 1

        if isNeeded(.cpu, forceAll: forceAll) {
            cpu = cpuMonitor.sample()
        }
        if isNeeded(.memory, forceAll: forceAll) {
            memory = memoryMonitor.sample()
        }
        if isNeeded(.gpu, forceAll: forceAll) {
            gpu = gpuMonitor.sample()
        }
        if isNeeded(.network, forceAll: forceAll) {
            network = networkMonitor.sample()
        }
        if isNeeded(.disk, forceAll: forceAll) {
            disk = diskMonitor.sample()
        }
        if isNeeded(.sensors, forceAll: forceAll) {
            sensors = sensorMonitor.sample()
        }
        if isNeeded(.system, forceAll: forceAll) {
            system = systemMonitor.sample()
        }

        // Slightly lower cadence for slower-changing items to keep CPU overhead near zero
        if forceAll || tickCount % 2 == 0 {
            if isNeeded(.processes, forceAll: forceAll) {
                processes = processMonitor.sample(topCount: 5)
            }
            if isNeeded(.battery, forceAll: forceAll) {
                battery = batteryMonitor.sample()
            }
        }
        if forceAll || tickCount % 5 == 0 {
            if isNeeded(.bluetooth, forceAll: forceAll) {
                bluetooth = bluetoothMonitor.sample()
            }
        }

        onMetricsUpdated?()
    }
}
