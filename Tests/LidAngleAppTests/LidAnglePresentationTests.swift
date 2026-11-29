import AppKit
import Testing
@testable import LidAngleApp

@MainActor
@Suite struct LidAnglePresentationTests {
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
