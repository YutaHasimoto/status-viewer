import Foundation
import IOKit

final class BluetoothMonitor {
    func sample() -> BluetoothMetrics {
        var devicesByKey: [String: BluetoothBatteryDevice] = [:]

        // Read battery percentages from IOKit HID / DeviceManagement services (no privileges or BT prompt needed)
        let serviceClasses = [
            "AppleDeviceManagementHIDEventService",
            "IOBluetoothHIDDriver",
            "AppleHSBluetoothDevice"
        ]

        for className in serviceClasses {
            var iterator: io_iterator_t = 0
            guard let matching = IOServiceMatching(className) else { continue }
            guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
                continue
            }
            defer { IOObjectRelease(iterator) }

            var service = IOIteratorNext(iterator)
            while service != 0 {
                defer {
                    IOObjectRelease(service)
                    service = IOIteratorNext(iterator)
                }

                var propsRef: Unmanaged<CFMutableDictionary>?
                guard IORegistryEntryCreateCFProperties(service, &propsRef, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                      let props = propsRef?.takeRetainedValue() as? [String: Any] else {
                    continue
                }

                guard let battery = (props["BatteryPercent"] as? NSNumber)?.intValue,
                      battery >= 0, battery <= 100 else {
                    continue
                }

                let name = (props["Product"] as? String)
                    ?? (props["DeviceName"] as? String)
                    ?? "Bluetooth デバイス"
                let addr = (props["DeviceAddress"] as? String)
                    ?? (props["SerialNumber"] as? String)
                    ?? name
                let transport = (props["Transport"] as? String) ?? ""
                let category = inferCategory(name: name, transport: transport)

                devicesByKey[addr] = BluetoothBatteryDevice(
                    id: addr,
                    name: name,
                    batteryPercent: battery,
                    category: category
                )
            }
        }

        let sorted = devicesByKey.values.sorted { $0.name < $1.name }
        return BluetoothMetrics(devices: sorted)
    }

    private func inferCategory(name: String, transport: String) -> String {
        let lower = name.lowercased()
        if lower.contains("keyboard") { return "keyboard" }
        if lower.contains("mouse") { return "computermouse" }
        if lower.contains("trackpad") { return "rectangle.and.hand.point.up.left" }
        if lower.contains("airpods") || lower.contains("headphone") || lower.contains("beats") { return "airpodspro" }
        if transport.lowercased().contains("bluetooth") { return "wave.3.right" }
        return "dot.radiowaves.left.and.right"
    }
}
