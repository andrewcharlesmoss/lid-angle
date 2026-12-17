import AppKit
import Testing
@testable import LidAngleApp

private final class FakeSensor: LidAngleDevice {
    var report: [UInt8]? = [1, 90, 0]
    var reads = 0
    var closes = 0

    func readReport() -> [UInt8]? {
        reads += 1
        return report
    }

    func close() { closes += 1 }
}

@Suite struct SensorRecoveryTests {
    @Test func cachedSensorIsClosedOnceAfterReadFailureAndReplacedAfterDelay() {
        let first = FakeSensor()
        let replacement = FakeSensor()
        var time = 10.0
        var acquisitions = 0
        let reader = LidAngleReader(acquire: {
            acquisitions += 1
            return acquisitions == 1 ? first : replacement
        }, now: { time })
        #expect((try? reader.readAngle().get()) == 90)
        first.report = nil
        #expect(throws: LidAngleReadError.self) { try reader.readAngle().get() }
        #expect(first.closes == 1)
        reader.close()
        #expect(first.closes == 1)
        time = 10.249
        #expect(throws: LidAngleReadError.self) { try reader.readAngle().get() }
        #expect(acquisitions == 1)
        time = 10.25
        #expect((try? reader.readAngle().get()) == 90)
        #expect(acquisitions == 2)
        #expect(first.reads == 2)
        reader.close()
        #expect(replacement.closes == 1)
    }

    @Test func shortReportsInvalidateHandlesButDockedSentinelIsValid() {
        for report in [[UInt8](), [1], [1, 90]] {
            let sensor = FakeSensor()
            sensor.report = report
            let reader = LidAngleReader(acquire: { sensor })
            #expect(throws: LidAngleReadError.self) { try reader.readAngle().get() }
            #expect(sensor.closes == 1)
        }
        let sensor = FakeSensor()
        sensor.report = [1, 1, 0]
        let reader = LidAngleReader(acquire: { sensor })
        #expect((try? reader.readAngle().get()) == 1)
        #expect(sensor.closes == 0)
        sensor.report = [1, 44, 1]
        #expect((try? reader.readAngle().get()) == 300)
    }

    @Test func discoveryBackoffIsBoundedAndSuccessfulReadResetsIt() {
        var time = 0.0
        var acquisitions = 0
        var available = false
        let sensor = FakeSensor()
        let reader = LidAngleReader(acquire: {
            acquisitions += 1
            guard available else { throw LidAngleReadError.noSensor }
            return sensor
        }, now: { time })
        for (index, delay) in [0.25, 0.5, 1.0, 2.0, 5.0, 5.0, 5.0].enumerated() {
            #expect(throws: LidAngleReadError.self) { try reader.readAngle().get() }
            #expect(acquisitions == index + 1)
            let deadline = time + delay
            time = deadline - 0.001
            #expect(throws: LidAngleReadError.self) { try reader.readAngle().get() }
            #expect(acquisitions == index + 1)
            time = deadline
        }
        available = true
        #expect((try? reader.readAngle().get()) == 90)
        sensor.report = nil
        #expect(throws: LidAngleReadError.self) { try reader.readAngle().get() }
        let previous = acquisitions
        let resetDeadline = time + 0.25
        time = resetDeadline - 0.001
        _ = reader.readAngle()
        #expect(acquisitions == previous)
        time = resetDeadline
        sensor.report = [1, 91, 0]
        #expect((try? reader.readAngle().get()) == 91)
        #expect(acquisitions == previous + 1)
    }

    @Test func openErrorsAreRetainedDuringBackoffAndWakeResetsRecoveryImmediately() {
        var acquisitions = 0
        let reader = LidAngleReader(acquire: {
            acquisitions += 1
            throw LidAngleReadError.openFailed
        }, now: { 5 })
        for _ in 0..<10 {
            if case .failure(.openFailed) = reader.readAngle() {} else { Issue.record("Open error was not retained") }
        }
        #expect(acquisitions == 1)
        reader.resetRecovery()
        _ = reader.readAngle()
        #expect(acquisitions == 2)
    }

    @Test func deinitialisationClosesOwnedSensor() {
        let sensor = FakeSensor()
        var reader: LidAngleReader? = LidAngleReader(acquire: { sensor })
        _ = reader?.readAngle()
        reader = nil
        #expect(sensor.closes == 1)
    }

    @Test func pollingGenerationsRejectQueuedTicksAcrossStopSleepAndRestart() {
        var lifecycle = SensorPollingLifecycle()
        #expect(lifecycle.start() == true)
        let initial = lifecycle.generation
        #expect(lifecycle.start() == false)
        #expect(lifecycle.accepts(initial))
        #expect(lifecycle.sleep() == true)
        #expect(lifecycle.sleep() == false)
        #expect(!lifecycle.accepts(initial))
        #expect(lifecycle.wake() == true)
        #expect(lifecycle.wake() == false)
        #expect(!lifecycle.accepts(initial))
        let awakened = lifecycle.generation
        #expect(lifecycle.accepts(awakened))
        lifecycle.stop()
        #expect(lifecycle.wake() == false)
        #expect(!lifecycle.accepts(awakened))
        #expect(lifecycle.start() == true)
        #expect(!lifecycle.accepts(awakened))
    }

    @Test @MainActor func controllerSleepStopAndRecoveryRejectOldTicksAndResetMovementBaseline() {
        let first = FakeSensor()
        let recovered = FakeSensor()
        recovered.report = [1, 150, 0]
        var acquisitions = 0
        var time = 0.0
        let reader = LidAngleReader(acquire: {
            acquisitions += 1
            return acquisitions == 1 ? first : recovered
        }, now: { time })
        let controller = LidAngleViewController(reader: reader)
        controller.start()
        controller.start()
        #expect(acquisitions == 1)
        #expect(first.reads == 1)
        #expect(controller.lastSensorAngle == 90)
        #expect(controller.lastCreakAngle == 90)
        first.report = nil
        controller.update(generation: 1)
        #expect(controller.lastSensorAngle == nil)
        #expect(controller.lastCreakAngle == nil)
        #expect(first.closes == 1)
        time = 0.25
        controller.update(generation: 1)
        #expect(controller.lastSensorAngle == 150)
        #expect(controller.lastCreakAngle == 150)
        controller.sleep()
        #expect(recovered.closes == 1)
        #expect(controller.lastCreakAngle == nil)
        controller.update(generation: 1)
        #expect(acquisitions == 2)
        controller.wake()
        #expect(acquisitions == 3)
        #expect(controller.lastCreakAngle == 150)
        controller.stop()
        controller.update(generation: 3)
        controller.wake()
        #expect(acquisitions == 3)
        #expect(controller.lastCreakAngle == nil)
        controller.stop()
        #expect(recovered.closes == 2)
    }

    @Test @MainActor func queuedWorkspaceNotificationsCannotRestartStoppedController() async {
        let sensor = FakeSensor()
        var acquisitions = 0
        let controller = LidAngleViewController(reader: LidAngleReader(acquire: {
            acquisitions += 1
            return sensor
        }))
        controller.start()
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.willSleepNotification, object: nil)
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.didWakeNotification, object: nil)
        controller.stop()
        for _ in 0..<5 { await Task.yield() }
        #expect(acquisitions == 1)
        #expect(sensor.closes == 1)
    }
    @Test @MainActor func releasingControllerReleasesSensorAndObservationLifetime() async {
        let sensor = FakeSensor()
        var acquisitions = 0
        var controller: LidAngleViewController? = LidAngleViewController(reader: LidAngleReader(acquire: {
            acquisitions += 1
            return sensor
        }))
        controller?.start()
        controller = nil
        #expect(sensor.closes == 1)
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.didWakeNotification, object: nil)
        for _ in 0..<5 { await Task.yield() }
        #expect(acquisitions == 1)
    }
}
