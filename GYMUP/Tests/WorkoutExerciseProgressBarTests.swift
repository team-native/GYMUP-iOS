import XCTest
@testable import GYMUP

final class WorkoutExerciseProgressBarTests: XCTestCase {
    /// 지금 운동 칸은 끝낸 세트 비율만큼 차고, 하나도 안 끝냈어도 조금은 보인다.
    func testActiveSegmentFillsWithCompletedSets() {
        func fill(_ completed: Int, of total: Int) -> Double {
            WorkoutExerciseProgressBar(
                exerciseIndex: 0, totalExerciseCount: 5, completedSetCount: completed, totalSetCount: total
            ).activeFill
        }
        XCTAssertEqual(fill(0, of: 4), WorkoutExerciseProgressBar.minimumActiveFill)
        XCTAssertEqual(fill(1, of: 4), 0.25)
        XCTAssertEqual(fill(4, of: 4), 1)
        XCTAssertEqual(fill(6, of: 4), 1)
        XCTAssertEqual(fill(0, of: 0), WorkoutExerciseProgressBar.minimumActiveFill)
    }
}
