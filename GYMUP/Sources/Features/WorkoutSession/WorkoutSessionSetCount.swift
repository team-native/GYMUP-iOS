import Foundation

/// 운동 중 세트 수를 늘리고 줄이는 규칙. 루틴 편집 화면과 같이 1~20세트로 제한한다.
extension WorkoutSessionExercise {
    static let maximumSetCount = 20

    var canAddSet: Bool { sets.count < Self.maximumSetCount }

    /// 이미 기록한 세트는 지우지 않는다. 아직 완료하지 않은 마지막 세트만 뺄 수 있다.
    var canRemoveSet: Bool { sets.count > 1 && sets.last?.isCompleted == false }

    /// 마지막 세트의 무게·횟수를 복사한 새 세트를 붙인다.
    @discardableResult
    mutating func appendSetCopyingLast() -> Bool {
        guard canAddSet else { return false }
        let lastSet = sets.last
        sets.append(WorkoutSessionSet(
            weightKilograms: lastSet?.weightKilograms ?? 0,
            repetitions: lastSet?.repetitions ?? 10
        ))
        return true
    }

    @discardableResult
    mutating func removeLastPendingSet() -> Bool {
        guard canRemoveSet else { return false }
        sets.removeLast()
        return true
    }
}

extension WorkoutSessionViewModel {
    /// 운동 중이고, 서버에 세트를 보내는 중이 아닐 때만 세트 수를 바꿀 수 있다.
    func canEditSetCount(of exerciseIndex: Int) -> Bool {
        hasStarted &&
            !isPaused &&
            !isFinished &&
            !isSubmittingWorkoutAction &&
            pendingSetSubmission == nil &&
            plan.exercises.indices.contains(exerciseIndex)
    }

    func canAddSet(to exerciseIndex: Int) -> Bool {
        canEditSetCount(of: exerciseIndex) && plan.exercises[exerciseIndex].canAddSet
    }

    func canRemoveSet(from exerciseIndex: Int) -> Bool {
        canEditSetCount(of: exerciseIndex) && plan.exercises[exerciseIndex].canRemoveSet
    }

    /// 마지막 세트의 무게·횟수를 복사해 세트를 하나 늘린다. 서버 운동이면 서버 계획을 먼저 바꾼다.
    @discardableResult
    func addSet(to exerciseIndex: Int) async -> Bool {
        guard canAddSet(to: exerciseIndex) else { return false }
        return await changeSetCount(of: exerciseIndex, by: 1)
    }

    /// 아직 하지 않은 마지막 세트를 뺀다. 서버 운동이면 서버 계획을 먼저 바꾼다.
    @discardableResult
    func removeSet(from exerciseIndex: Int) async -> Bool {
        guard canRemoveSet(from: exerciseIndex) else { return false }
        return await changeSetCount(of: exerciseIndex, by: -1)
    }

    private func changeSetCount(of exerciseIndex: Int, by delta: Int) async -> Bool {
        if let serverWorkoutID, let serverWorkoutVersion {
            let exercise = plan.exercises[exerciseIndex]
            let request = UpdateWorkoutPlannedSetsRequest(
                sets: exercise.sets.count + delta,
                expectedVersion: serverWorkoutVersion
            )
            guard await submitPlannedSets(request, exerciseIndex: exerciseIndex, delta: delta,
                                          workoutID: serverWorkoutID, exerciseID: exercise.id) else { return false }
        }
        return applySetCountChange(exerciseIndex: exerciseIndex, delta: delta)
    }

    /// 서버가 계획을 바꾼 뒤에만 화면의 세트 수를 바꾼다. 실패하면 오류를 띄우고 그대로 둔다.
    private func submitPlannedSets(
        _ request: UpdateWorkoutPlannedSetsRequest,
        exerciseIndex: Int,
        delta: Int,
        workoutID: String,
        exerciseID: String
    ) async -> Bool {
        let action = FailedWorkoutServerAction.changeSetCount(exerciseIndex: exerciseIndex, delta: delta)
        guard let planner = progressService as? WorkoutSetPlanning else {
            failServerAction(action, error: APIClientError.invalidBaseURL)
            return false
        }
        isSubmittingWorkoutAction = true
        clearServerActionError()
        defer { isSubmittingWorkoutAction = false }
        do {
            let response = try await planner.updatePlannedSets(
                workoutId: workoutID, exerciseId: exerciseID, request: request
            )
            guard response.workoutId == workoutID,
                  response.exerciseId == exerciseID,
                  response.plannedSets == request.sets,
                  response.version >= request.expectedVersion else {
                throw APIClientError.invalidResponse
            }
            serverWorkoutVersion = response.version
            return true
        } catch {
            failServerAction(action, error: error)
            return false
        }
    }
}

/// 세트 표 아래 '세트 빼기 / 세트 추가' 버튼에 넘기는 동작 묶음.
struct WorkoutSetCountActions {
    var canAdd: Bool
    var canRemove: Bool
    var onAdd: () -> Void
    var onRemove: () -> Void
}
