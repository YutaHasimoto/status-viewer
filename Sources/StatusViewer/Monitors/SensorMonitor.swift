import CoreFoundation
import Darwin
import Foundation
import IOKit

// MARK: - Read-only Apple Silicon IOHID Temperature Reader

private final class HIDTemperatureReader {
    private typealias CreateClientFn = @convention(c) (CFAllocator?) -> Unmanaged<CFTypeRef>?
    private typealias SetMatchingFn = @convention(c) (CFTypeRef, CFDictionary) -> Void
    private typealias CopyServicesFn = @convention(c) (CFTypeRef) -> Unmanaged<CFArray>?
    private typealias CopyPropertyFn = @convention(c) (CFTypeRef, CFString) -> Unmanaged<CFTypeRef>?
    private typealias CopyEventFn = @convention(c) (CFTypeRef, Int64, Int32, Int64) -> Unmanaged<CFTypeRef>?
    private typealias GetFloatValueFn = @convention(c) (CFTypeRef, UInt32) -> Double

    private var handle: UnsafeMutableRawPointer?
    private var client: CFTypeRef?
    private var copyServices: CopyServicesFn?
    private var copyProperty: CopyPropertyFn?
    private var copyEvent: CopyEventFn?
    private var getFloatValue: GetFloatValueFn?

    init() {
        guard let h = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY | RTLD_LOCAL) else {
            return
        }

        guard let pCreate = dlsym(h, "IOHIDEventSystemClientCreate"),
              let pSetMatching = dlsym(h, "IOHIDEventSystemClientSetMatching"),
              let pCopyServices = dlsym(h, "IOHIDEventSystemClientCopyServices"),
              let pCopyProperty = dlsym(h, "IOHIDServiceClientCopyProperty"),
              let pCopyEvent = dlsym(h, "IOHIDServiceClientCopyEvent"),
              let pGetFloat = dlsym(h, "IOHIDEventGetFloatValue") else {
            dlclose(h)
            return
        }

        let createFn = unsafeBitCast(pCreate, to: CreateClientFn.self)
        let setMatchingFn = unsafeBitCast(pSetMatching, to: SetMatchingFn.self)
        let copyServicesFn = unsafeBitCast(pCopyServices, to: CopyServicesFn.self)
        let copyPropertyFn = unsafeBitCast(pCopyProperty, to: CopyPropertyFn.self)
        let copyEventFn = unsafeBitCast(pCopyEvent, to: CopyEventFn.self)
        let getFloatFn = unsafeBitCast(pGetFloat, to: GetFloatValueFn.self)

        guard let c = createFn(kCFAllocatorDefault)?.takeRetainedValue() else {
            dlclose(h)
            return
        }
        let matching: CFDictionary = [
            "PrimaryUsagePage": 0xff00,
            "PrimaryUsage": 5
        ] as CFDictionary
        setMatchingFn(c, matching)

        handle = h
        copyServices = copyServicesFn
        copyProperty = copyPropertyFn
        copyEvent = copyEventFn
        getFloatValue = getFloatFn
        client = c
    }

    deinit {
        client = nil
        if let h = handle {
            dlclose(h)
        }
    }

    func readTemperatures() -> [TemperatureReading] {
        guard let client,
              let copyServices,
              let copyProperty,
              let copyEvent,
              let getFloatValue else {
            return []
        }

        guard let servicesArray = copyServices(client)?.takeRetainedValue() else {
            return []
        }

        let count = CFArrayGetCount(servicesArray)
        var grouped: [String: [Double]] = [:]

        for i in 0..<count {
            guard let rawPtr = CFArrayGetValueAtIndex(servicesArray, i) else { continue }
            let service = Unmanaged<CFTypeRef>.fromOpaque(rawPtr).takeUnretainedValue()

            guard let event = copyEvent(service, 15, 0, 0)?.takeRetainedValue() else {
                continue
            }
            let temp = getFloatValue(event, 15 << 16)
            guard temp.isFinite, temp > 5.0, temp < 125.0 else { continue }

            let name: String
            if let prop = copyProperty(service, "Product" as CFString)?.takeRetainedValue() as? String,
               !prop.isEmpty {
                name = friendlySensorName(prop)
            } else {
                name = "Sensor \(i)"
            }
            grouped[name, default: []].append(temp)
        }

        return grouped.map { key, values in
            let avg = values.reduce(0, +) / Double(values.count)
            return TemperatureReading(id: key, name: key, celsius: avg)
        }
        .sorted { $0.celsius > $1.celsius }
    }

    private func friendlySensorName(_ raw: String) -> String {
        let lower = raw.lowercased()
        if lower.contains("pmu tdie") || lower.contains("soc mtr") {
            return "SoC ダイ"
        } else if lower.contains("pmu tdev") {
            return "PMU 周辺"
        } else if lower.contains("gas gauge") || lower.contains("battery") {
            return "バッテリー"
        } else if lower.contains("nand") || lower.contains("ssd") {
            return "SSD / NAND"
        } else if lower.contains("gpu") {
            return "GPU"
        } else if lower.contains("cpu") {
            return "CPU"
        }
        return raw
    }
}

// MARK: - SensorMonitor

final class SensorMonitor {
    private let smc = ReadOnlySMC()
    private let hidTemps = HIDTemperatureReader()

    func sample() -> SensorMetrics {
        let thermal: ThermalLevel
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: thermal = .nominal
        case .fair: thermal = .fair
        case .serious: thermal = .serious
        case .critical: thermal = .critical
        @unknown default: thermal = .nominal
        }

        let temps = hidTemps.readTemperatures()
        let fans = smc.readFans()

        return SensorMetrics(
            thermalLevel: thermal,
            temperatures: temps,
            fans: fans
        )
    }
}
