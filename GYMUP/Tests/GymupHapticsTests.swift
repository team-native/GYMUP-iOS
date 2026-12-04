import XCTest
@testable import GYMUP

@MainActor
final class GymupHapticsTests: XCTestCase {
    func testEachEventUsesAgreedFeedbackStrength() {
        XCTAssertEqual(GymupHapticEvent.selection.feedback, .selection)
        XCTAssertEqual(GymupHapticEvent.setCompleted.feedback, .impact(.medium))
        XCTAssertEqual(GymupHapticEvent.restFinished.feedback, .notification(.success))
        XCTAssertEqual(GymupHapticEvent.workoutCompleted.feedback, .impact(.heavy))
        XCTAssertEqual(GymupHapticEvent.reward.feedback, .notification(.success))
        XCTAssertEqual(GymupHapticEvent.error.feedback, .notification(.error))
    }

    func testPlayPerformsFeedbackWhenEnabled() {
        var performed: [GymupHapticFeedback] = []

        GymupHaptics.play(.setCompleted, isEnabled: true) { performed.append($0) }

        XCTAssertEqual(performed, [.impact(.medium)])
    }

    func testPlayDoesNothingWhenHapticsSettingIsOff() {
        var performed: [GymupHapticFeedback] = []

        for event in GymupHapticEvent.allCases {
            GymupHaptics.play(event, isEnabled: false) { performed.append($0) }
        }

        XCTAssertTrue(performed.isEmpty)
    }
}
