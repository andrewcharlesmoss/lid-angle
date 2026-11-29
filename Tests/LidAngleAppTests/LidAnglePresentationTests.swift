import AppKit
import Testing
@testable import LidAngleApp

@MainActor
@Suite struct LidAnglePresentationTests {
    @Test func enablingMenuBarShowsTheCurrentReadingBeforeAnotherPoll() throws {
        _ = NSApplication.shared
        let controller = LidAngleViewController()
        let view = try #require(controller.view as? LidAngleView)
        defer { controller.setMenuBarDisplayEnabled(false) }

        controller.displayReading(.success(112))
        view.menuBarCheckbox.performClick(nil)
        let button = try #require(controller.statusItem?.button)
        #expect(button.title == "Open 68°")
        #expect(button.toolTip == "0 degrees is fully open.")

        view.closedButton.performClick(nil)
        #expect(button.title == "Closed 112°")
        controller.setMenuBarDisplayEnabled(false)
        #expect(controller.statusItem == nil)
        controller.setMenuBarDisplayEnabled(true)
        #expect(controller.statusItem?.button?.title == "Closed 112°")
        #expect(controller.statusItem?.button?.toolTip == "0 degrees is closed.")
    }

    @Test func enablingMenuBarWhileDockedOrUnavailableShowsTheSensorStatus() {
        _ = NSApplication.shared
        let controller = LidAngleViewController()
        defer { controller.setMenuBarDisplayEnabled(false) }

        controller.displayReading(.success(1))
        controller.setMenuBarDisplayEnabled(true)
        #expect(controller.statusItem?.button?.title == "Docked")
        #expect(controller.statusItem?.button?.toolTip == "The lid angle sensor reports docked mode.")

        controller.setMenuBarDisplayEnabled(false)
        controller.displayReading(.failure(.noSensor))
        controller.setMenuBarDisplayEnabled(true)
        #expect(controller.statusItem?.button?.title == "--°")
        #expect(controller.statusItem?.button?.toolTip == LidAngleReadError.noSensor.userMessage)
    }

    @Test func changingReferenceRedisplaysTheCurrentReadingWithoutMovingTheLid() throws {
        _ = NSApplication.shared
        let controller = LidAngleViewController()
        let view = try #require(controller.view as? LidAngleView)
        controller.displayReading(.success(112))
        #expect(view.angleLabel.stringValue == "68°")
        #expect(view.visualiser.angle == 112)

        view.closedButton.performClick(nil)
        #expect(view.angleLabel.stringValue == "112°")
        #expect(view.visualiser.angle == 112)

        view.fullyOpenButton.performClick(nil)
        #expect(view.angleLabel.stringValue == "68°")
    }

    @Test func dockedAndUnavailableReadingsSurviveModeChangesUntilAFreshAngleArrives() throws {
        _ = NSApplication.shared
        let controller = LidAngleViewController()
        let view = try #require(controller.view as? LidAngleView)
        controller.displayReading(.success(112))
        controller.displayReading(.success(1))
        view.closedButton.performClick(nil)
        #expect(view.angleLabel.stringValue == "Docked")
        #expect(view.visualiser.angle == 0)

        controller.displayReading(.failure(.noSensor))
        view.fullyOpenButton.performClick(nil)
        #expect(view.angleLabel.stringValue == "--")
        #expect(view.statusLabel.stringValue == LidAngleReadError.noSensor.userMessage)
        #expect(view.visualiser.angle == 105)

        controller.displayReading(.success(113))
        #expect(view.angleLabel.stringValue == "67°")
        #expect(view.visualiser.angle == 113)
    }
}
