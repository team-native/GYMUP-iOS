import Foundation

/// 운동 중 한 운동의 계획 세트 수를 바꾸는 요청. 원본 루틴은 그대로 두고 이번 운동 기록의 계획만 바뀐다.
struct UpdateWorkoutPlannedSetsRequest: Codable, Equatable {
    let sets: Int
    let expectedVersion: Int
}

struct UpdateWorkoutPlannedSetsResponse: Codable, Equatable {
    let workoutId: String
    let exerciseId: String
    let plannedSets: Int
    let recordedSets: Int
    let version: Int
}

protocol WorkoutSetPlanning {
    func updatePlannedSets(
        workoutId: String,
        exerciseId: String,
        request: UpdateWorkoutPlannedSetsRequest
    ) async throws -> UpdateWorkoutPlannedSetsResponse
}
