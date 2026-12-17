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

protocol LidAngleDevice: AnyObject {
    func readReport() -> [UInt8]?
    func close()
}

private final class HIDLidAngleDevice: LidAngleDevice {
    private let device: IOHIDDevice
    private var isOpen = true

    init(device: IOHIDDevice) { self.device = device }

    func readReport() -> [UInt8]? {
        var report = [UInt8](repeating: 0, count: 8)
        var length = report.count
        let result = IOHIDDeviceGetReport(device, kIOHIDReportTypeFeature, CFIndex(1), &report, &length)
        guard result == kIOReturnSuccess, length >= 3, length <= report.count else { return nil }
        return Array(report.prefix(length))
    }

    func close() {
        guard isOpen else { return }
        isOpen = false
        IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
    }

    deinit { close() }

    static func openSensor() throws -> any LidAngleDevice {
        guard let device = findSensor() else { throw LidAngleReadError.noSensor }
        guard IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess else {
            throw LidAngleReadError.openFailed
        }
        return HIDLidAngleDevice(device: device)
    }

    private static func findSensor() -> IOHIDDevice? {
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

final class LidAngleReader {
    private var device: (any LidAngleDevice)?
    private let acquire: () throws -> any LidAngleDevice
    private let now: () -> TimeInterval
    private let retryDelays: [TimeInterval] = [0.25, 0.5, 1, 2, 5]
    private var failures = 0
    private var retryAt: TimeInterval = 0
    private var lastError: LidAngleReadError = .noSensor

    init(
        acquire: @escaping () throws -> any LidAngleDevice = HIDLidAngleDevice.openSensor,
        now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }
    ) {
        self.acquire = acquire
        self.now = now
    }

    deinit { close() }

    func readAngle() -> Result<Int, LidAngleReadError> {
        guard device != nil || now() >= retryAt else { return .failure(lastError) }
        do {
            if device == nil { device = try acquire() }
            guard let report = device?.readReport(), report.count >= 3 else {
                throw LidAngleReadError.readFailed
            }
            failures = 0
            retryAt = 0
            return .success(Int(report[1]) | (Int(report[2]) << 8))
        } catch {
            close()
            lastError = (error as? LidAngleReadError) ?? .readFailed
            retryAt = now() + retryDelays[min(failures, retryDelays.count - 1)]
            failures = min(failures + 1, retryDelays.count - 1)
            return .failure(lastError)
        }
    }

    func close() {
        device?.close()
        device = nil
    }

    func resetRecovery() {
        close()
        failures = 0
        retryAt = 0
    }
}
