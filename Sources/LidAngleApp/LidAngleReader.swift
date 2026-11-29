import Foundation
import IOKit.hid

enum LidAngleReadError: Error {
    case noSensor
    case openFailed
    case readFailed

    var userMessage: String {
        switch self {
        case .noSensor:
            "No compatible lid angle sensor was found. This requires a MacBook that exposes the compatible HID lid angle sensor."
        case .openFailed:
            "The lid angle sensor was found, but macOS would not let this app open it."
        case .readFailed:
            "The lid angle sensor did not return a readable feature report."
        }
    }
}

final class LidAngleReader {
    private var device: IOHIDDevice?
    private var isOpen = false

    deinit {
        close()
    }

    func readAngle() -> Result<Int, LidAngleReadError> {
        do {
            let device = try openedDevice()
            var report = [UInt8](repeating: 0, count: 8)
            var length = report.count

            let result = IOHIDDeviceGetReport(
                device,
                kIOHIDReportTypeFeature,
                CFIndex(1),
                &report,
                &length
            )

            guard result == kIOReturnSuccess, length >= 3 else {
                return .failure(.readFailed)
            }

            let low = Int(report[1])
            let high = Int(report[2]) << 8
            return .success(high | low)
        } catch let error as LidAngleReadError {
            return .failure(error)
        } catch {
            return .failure(.readFailed)
        }
    }

    func close() {
        if let device, isOpen {
            IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        device = nil
        isOpen = false
    }

    private func openedDevice() throws -> IOHIDDevice {
        if let device, isOpen {
            return device
        }

        guard let foundDevice = findSensor() else {
            throw LidAngleReadError.noSensor
        }

        let result = IOHIDDeviceOpen(foundDevice, IOOptionBits(kIOHIDOptionsTypeNone))
        guard result == kIOReturnSuccess else {
            throw LidAngleReadError.openFailed
        }

        device = foundDevice
        isOpen = true
        return foundDevice
    }

    private func findSensor() -> IOHIDDevice? {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))

        let matching: [String: Any] = [
            kIOHIDVendorIDKey: 0x05AC,
            kIOHIDProductIDKey: 0x8104,
            kIOHIDDeviceUsagePageKey: 0x0020,
            kIOHIDDeviceUsageKey: 0x008A
        ]

        IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)
        guard IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess else {
            return nil
        }
        defer {
            IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        }

        guard let devices = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice> else {
            return nil
        }

        for candidate in devices {
            guard IOHIDDeviceOpen(candidate, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess else {
                continue
            }

            var report = [UInt8](repeating: 0, count: 8)
            var length = report.count
            let result = IOHIDDeviceGetReport(
                candidate,
                kIOHIDReportTypeFeature,
                CFIndex(1),
                &report,
                &length
            )
            IOHIDDeviceClose(candidate, IOOptionBits(kIOHIDOptionsTypeNone))

            if result == kIOReturnSuccess, length >= 3 {
                return candidate
            }
        }

        return nil
    }
}
