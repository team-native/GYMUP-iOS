import XCTest
@testable import GYMUP

final class OnboardingProgressTests: XCTestCase {
    func testFlowStepsMapToFilledSegments() {
        XCTAssertEqual(OnboardingProgress.filledSteps(forFlowStep: 2), 0) // 환영
        XCTAssertEqual(OnboardingProgress.filledSteps(forFlowStep: 3), 1) // 경험
        XCTAssertEqual(OnboardingProgress.filledSteps(forFlowStep: 6), 4) // 목표
        XCTAssertEqual(OnboardingProgress.filledSteps(forFlowStep: 7), 4) // 목표 생성 이후는 꽉 찬 상태
        XCTAssertEqual(OnboardingProgress.filledSteps(forFlowStep: 0), 0)
    }

    func testSegmentFillFractionGrowsLeftToRight() {
        let filled = 1.5
        XCTAssertEqual(OnboardingProgress.fillFraction(forSegment: 0, filled: filled), 1)
        XCTAssertEqual(OnboardingProgress.fillFraction(forSegment: 1, filled: filled), 0.5)
        XCTAssertEqual(OnboardingProgress.fillFraction(forSegment: 2, filled: filled), 0)
        XCTAssertEqual(OnboardingProgress.fillFraction(forSegment: 3, filled: filled), 0)
    }
}
