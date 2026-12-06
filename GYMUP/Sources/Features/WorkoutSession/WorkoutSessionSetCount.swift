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

    /// 서버와 함께 진행하는 운동은 시작 때 정한 세트 수까지만 늘릴 수 있다(뺐던 세트를 되돌리는 용도).
    /// 서버가 계획 밖의 세트를 `setIndex is outside the planned range`로 거부하기 때문이다.
    func canAddSet(to exerciseIndex: Int) -> Bool {
        guard canEditSetCount(of: exerciseIndex) else { return false }
        let exercise = plan.exercises[exerciseIndex]
        guard exercise.canAddSet else { return false }
        guard serverWorkoutID != nil else { return true }
        return exercise.sets.count < plannedSetCounts[exercise.id, default: 0]
    }

    static func setCounts(of plan: WorkoutSessionPlan) -> [String: Int] {
        Dictionary(plan.exercises.map { ($0.id, $0.sets.count) }, uniquingKeysWith: max)
    }

    func canRemoveSet(from exerciseIndex: Int) -> Bool {
        canEditSetCount(of: exerciseIndex) && plan.exercises[exerciseIndex].canRemoveSet
    }
}

/// 세트 표 아래 '세트 빼기 / 세트 추가' 버튼에 넘기는 동작 묶음.
struct WorkoutSetCountActions {
    var canAdd: Bool
    var canRemove: Bool
    var onAdd: () -> Void
    var onRemove: () -> Void
}
