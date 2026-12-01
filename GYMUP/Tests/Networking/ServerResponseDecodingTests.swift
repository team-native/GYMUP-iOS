import Foundation
import XCTest
@testable import GYMUP

// 실제 서버(GYMUP-Backend kotlin-api)가 null이나 생략된 필드로 응답하는 경우의 디코딩 회귀 테스트.
final class ServerResponseDecodingTests: NetworkingTestCase {
    @MainActor
    func testNextSetDecodesNullRestEndsAt() async throws {
        installJSONResponses([
            "/api/v1/workouts/workout-1/next-set": (
                200,
                [
                    "exerciseId": "exercise-1",
                    "exerciseName": "Exercise",
                    "setIndex": 1,
                    "weight": 0,
                    "reps": 0,
                    "restEndsAt": NSNull()
                ] as [String: Any]
            )
        ])
        let service = try WorkoutReadAPIService(client: makeClient(token: "test-token"))

        let nextSet = try await service.nextSet(workoutId: "workout-1")

        XCTAssertEqual(nextSet.setIndex, 1)
        XCTAssertNil(nextSet.restEndsAt)
    }

    @MainActor
    func testPreviousRecordDecodesResponseWithoutHistoryFields() async throws {
        installJSONResponses([
            "/api/v1/exercises/exercise-1/previous-record": (
                200,
                [
                    "exerciseId": "exercise-1",
                    "hasPreviousRecord": false
                ] as [String: Any]
            )
        ])
        let service = try ExerciseReadAPIService(client: makeClient(token: "test-token"))

        let record = try await service.previousRecord(exerciseId: "exercise-1")

        XCTAssertFalse(record.hasPreviousRecord)
        XCTAssertNil(record.weight)
        XCTAssertNil(WorkoutSessionPreviousRecord(response: record))
    }

    func testPreviousRecordWithMissingHistoryFieldsIsRejected() {
        let malformed = PreviousExerciseRecordResponse(
            exerciseId: "exercise-1",
            hasPreviousRecord: true,
            weight: nil,
            reps: nil,
            setIndex: nil,
            performedAt: nil
        )

        XCTAssertNil(WorkoutSessionPreviousRecord(response: malformed))
    }
}
