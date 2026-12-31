import Foundation
import IOKit
import IOKit.ps

final class BatteryMonitor {
    private let smc = ReadOnlySMC()

    func sample() -> BatteryMetrics {
        var metrics = sampleFromSmartBattery()
        if !metrics.isPresent {
            metrics = sampleFromPowerSources()
        }
        return metrics
    }

    private func sampleFromSmartBattery() -> BatteryMetrics {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return BatteryMetrics(isPresent: false) }
        defer { IOObjectRelease(service) }

        var propsRef: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &propsRef, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let props = propsRef?.takeRetainedValue() as? [String: Any] else {
            return BatteryMetrics(isPresent: false)
        }

        let currentCap = (props["CurrentCapacity"] as? NSNumber)?.intValue ?? 0
        let maxCap = (props["MaxCapacity"] as? NSNumber)?.intValue ?? 100
        let percentage = maxCap > 0 ? min(100, max(0, Int((Double(currentCap) / Double(maxCap) * 100.0).rounded()))) : currentCap

        let isCharging = (props["IsCharging"] as? Bool) ?? false
        let externalConnected = (props["ExternalConnected"] as? Bool) ?? false
        let fullyCharged = (props["FullyCharged"] as? Bool) ?? false
        let cycleCount = (props["CycleCount"] as? NSNumber)?.intValue

        var timeRemaining: Int?
        if let rawTime = (props["TimeRemaining"] as? NSNumber)?.intValue, rawTime > 0, rawTime < 65535 {
            timeRemaining = rawTime
        }

        var healthPercent: Double?
        if let rawMax = (props["AppleRawMaxCapacity"] as? NSNumber)?.doubleValue,
           let designCap = (props["DesignCapacity"] as? NSNumber)?.doubleValue,
           designCap > 0 {
            healthPercent = min(100.0, (rawMax / designCap) * 100.0)
        }

        var tempC: Double?
        if let rawTemp = (props["Temperature"] as? NSNumber)?.doubleValue, rawTemp > 0 {
            // AppleSmartBattery reports Temperature in 0.01 °C
            tempC = rawTemp / 100.0
        }

        // Power telemetry from AppleSmartBattery (milliwatts) + real-time AppleSMC (watts)
        let telemetry = props["PowerTelemetryData"] as? [String: Any]
        let telemetryInputW: Double? = (telemetry?["SystemPowerIn"] as? NSNumber).map { max(0, $0.doubleValue / 1000.0) }
        let telemetryLoadW: Double? = (telemetry?["SystemLoad"] as? NSNumber).map { max(0, $0.doubleValue / 1000.0) }
        let telemetryBatW: Double? = (telemetry?["BatteryPower"] as? NSNumber).map { Double($0.int64Value) / 1000.0 }

        var fallbackBatW: Double?
        if let voltageMV = (props["Voltage"] as? NSNumber)?.doubleValue,
           let amperageMA = (props["InstantAmperage"] as? NSNumber)?.int64Value {
            let watts = (voltageMV / 1000.0) * (Double(amperageMA) / 1000.0)
            if watts.isFinite {
                fallbackBatW = watts
            }
        }

        let smcPower = smc.readPower()

        // 1. Input power (adapter / USB-C / MagSafe DC-in)
        let inputWatts: Double?
        if let smcIn = smcPower.dcInWatts {
            inputWatts = max(0, smcIn)
        } else if let telIn = telemetryInputW {
            inputWatts = telIn
        } else if !externalConnected {
            inputWatts = 0.0
        } else {
            inputWatts = nil
        }

        // 2. System load (total Mac consumption)
        let systemLoadWatts: Double?
        if let smcLoad = smcPower.systemTotalWatts {
            systemLoadWatts = max(0, smcLoad)
        } else if let telLoad = telemetryLoadW {
            systemLoadWatts = telLoad
        } else if let inW = inputWatts, let batW = (telemetryBatW ?? fallbackBatW) {
            systemLoadWatts = max(0, inW - batW)
        } else {
            systemLoadWatts = nil
        }

        // 3. Battery output (discharge) & charging power
        // Signed battery net power: positive = charging, negative = discharging (outputting from battery)
        let signedBatW = telemetryBatW ?? fallbackBatW
        let outputWatts: Double?
        let chargingWatts: Double?

        if let inW = inputWatts, let loadW = systemLoadWatts {
            let netDiff = inW - loadW // > 0 means excess input (charging), < 0 means battery supplying deficit (output)
            if netDiff < -0.2 {
                outputWatts = abs(netDiff)
                chargingWatts = nil
            } else if netDiff > 0.2 {
                outputWatts = 0.0
                chargingWatts = netDiff
            } else if let sb = signedBatW, sb < -0.2 {
                outputWatts = abs(sb)
                chargingWatts = nil
            } else if let sb = signedBatW, sb > 0.2 {
                outputWatts = 0.0
                chargingWatts = sb
            } else {
                outputWatts = 0.0
                chargingWatts = nil
            }
        } else if let sb = signedBatW {
            outputWatts = sb < 0 ? abs(sb) : 0.0
            chargingWatts = sb > 0.2 ? sb : nil
        } else if let railW = smcPower.batteryRailWatts {
            outputWatts = max(0, railW)
            chargingWatts = nil
        } else {
            outputWatts = nil
            chargingWatts = nil
        }

        var adapterWatts: Int?
        if let adapter = props["AdapterDetails"] as? [String: Any],
           let watts = (adapter["Watts"] as? NSNumber)?.intValue, watts > 0 {
            adapterWatts = watts
        }

        return BatteryMetrics(
            isPresent: true,
            percentage: percentage,
            isCharging: isCharging,
            isPluggedIn: externalConnected,
            isCharged: fullyCharged,
            timeRemainingMinutes: timeRemaining,
            healthPercent: healthPercent,
            cycleCount: cycleCount,
            temperatureCelsius: tempC,
            inputPowerWatts: inputWatts,
            systemLoadWatts: systemLoadWatts,
            outputPowerWatts: outputWatts,
            chargingPowerWatts: chargingWatts,
            adapterWatts: adapterWatts
        )
    }

    private func sampleFromPowerSources() -> BatteryMetrics {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else {
            return BatteryMetrics(isPresent: false)
        }

        for ps in list {
            guard let desc = IOPSGetPowerSourceDescription(info, ps)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }
            guard (desc[kIOPSTypeKey as String] as? String) == (kIOPSInternalBatteryType as String) else {
                continue
            }
            let current = (desc[kIOPSCurrentCapacityKey as String] as? Int) ?? 0
            let maxCap = (desc[kIOPSMaxCapacityKey as String] as? Int) ?? 100
            let pct = maxCap > 0 ? min(100, max(0, current * 100 / maxCap)) : 0
            let isCharging = (desc[kIOPSIsChargingKey as String] as? Bool) ?? false
            let isCharged = (desc[kIOPSIsChargedKey as String] as? Bool) ?? false
            let powerState = (desc[kIOPSPowerSourceStateKey as String] as? String) ?? ""
            let isPlugged = powerState == (kIOPSACPowerValue as String)
            let timeRem = (desc[kIOPSTimeToEmptyKey as String] as? Int).flatMap { $0 > 0 ? $0 : nil }

            return BatteryMetrics(
                isPresent: true,
                percentage: pct,
                isCharging: isCharging,
                isPluggedIn: isPlugged,
                isCharged: isCharged,
                timeRemainingMinutes: timeRem
            )
        }

        return BatteryMetrics(isPresent: false)
    }
}
