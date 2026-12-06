import Foundation
import Observation

@Observable
@MainActor
final class WorkoutSessionViewModel {
    private(set) var plan: WorkoutSessionPlan
    /// 운동을 시작할 때 서버와 맞춘 운동별 세트 수. 서버는 이보다 많은 세트를 받지 않는다.
    let plannedSetCounts: [String: Int]
    var currentExerciseIndex = 0
    var now: Date
    var finishedAt: Date?
    var serverCompletionData: WorkoutCompletionData?
    var notice: String?
    private(set) var serverWorkoutID: String?
    var serverWorkoutVersion: Int?
    let historyStore: HistoryStore
    let goalSettings: OnboardingStoredSettings?
    private let previousRecordService: WorkoutPreviousRecordLoading?
    let completionService: WorkoutCompletionProcessing?
    let rewardService: WorkoutRewardReading?
    var isLoadingReward = false
    var rewardErrorMessage: String?
    let exerciseGuidance: WorkoutExerciseGuidanceViewModel
    let nextSetService: WorkoutNextSetReading?
    let progressService: WorkoutSessionProgressing?
    private(set) var previousRecordErrors: [String: String] = [:]
    private(set) var loadingPreviousRecordExerciseIDs: Set<String> = []
    var nextSetPreview: NextWorkoutSetResponse?
    var nextSetPreviewError: String?
    var isLoadingNextSetPreview = false
    var isSubmittingWorkoutAction = false
    var serverActionErrorMessage: String?
    var failedServerAction: FailedWorkoutServerAction?

    var pendingSetSubmission: PendingWorkoutSetSubmission?
    var pendingExerciseAdvance: AdvanceWorkoutExerciseRequest?
    var pendingRestStart: PendingWorkoutRestStart?
    var pendingWorkoutCompletion: PendingWorkoutCompletion?

    var hasPendingServerSetSubmission: Bool { pendingSetSubmission != nil }
    var isServerManagedRest = false

    private(set) var startedAt: Date?
    var pausedAt: Date?
    var accumulatedPauseSeconds: TimeInterval = 0
    var restEndsAt: Date?
    var activeRestDurationSeconds = 0

    init(
        routineID: String,
        startedAt: Date = Date(),
        startsImmediately: Bool = true,
        historyStore: HistoryStore? = nil,
        goalSettings: OnboardingStoredSettings? = .load(),
        previousRecordService: WorkoutPreviousRecordLoading? = nil,
        exerciseGuidanceService: ExerciseGuidanceReading? = nil,
        progressService: WorkoutSessionProgressing? = nil,
        nextSetService: WorkoutNextSetReading? = nil,
        completionService: WorkoutCompletionProcessing? = nil,
        rewardService: WorkoutRewardReading? = nil
    ) {
        let samplePlan = WorkoutSessionPlan.sample(for: routineID)
        plan = samplePlan
        plannedSetCounts = Self.setCounts(of: samplePlan)
        self.startedAt = startsImmediately ? startedAt : nil
        now = startedAt
        self.historyStore = historyStore ?? HistoryStore()
        self.goalSettings = goalSettings
        self.previousRecordService = previousRecordService
        self.completionService = completionService
        self.rewardService = rewardService
        exerciseGuidance = WorkoutExerciseGuidanceViewModel(service: exerciseGuidanceService)
        self.progressService = progressService
        self.nextSetService = nextSetService
        serverWorkoutID = nil
    }

    init(
        plan: WorkoutSessionPlan,
        startedAt: Date = Date(),
        startsImmediately: Bool = true,
        historyStore: HistoryStore? = nil,
        goalSettings: OnboardingStoredSettings? = .load(),
        previousRecordService: WorkoutPreviousRecordLoading? = nil,
        exerciseGuidanceService: ExerciseGuidanceReading? = nil,
        serverWorkoutID: String? = nil,
        serverWorkoutVersion: Int? = nil,
        progressService: WorkoutSessionProgressing? = nil,
        nextSetService: WorkoutNextSetReading? = nil,
        completionService: WorkoutCompletionProcessing? = nil,
        rewardService: WorkoutRewardReading? = nil
    ) {
        self.plan = plan
        plannedSetCounts = Self.setCounts(of: plan)
        self.startedAt = startsImmediately ? startedAt : nil
        now = startedAt
        self.historyStore = historyStore ?? HistoryStore()
        self.goalSettings = goalSettings
        self.previousRecordService = previousRecordService
        self.completionService = completionService
        self.rewardService = rewardService
        exerciseGuidance = WorkoutExerciseGuidanceViewModel(service: exerciseGuidanceService)
        self.serverWorkoutID = serverWorkoutID
        self.serverWorkoutVersion = serverWorkoutVersion
        self.progressService = progressService
        self.nextSetService = nextSetService
    }

    var isPaused: Bool { pausedAt != nil }
    var hasStarted: Bool { startedAt != nil }
    var isFinished: Bool { finishedAt != nil }
    var isResting: Bool { !isPaused && restEndsAt.map { $0 > now } == true }
    var completedExerciseCount: Int { plan.exercises.filter(\.isComplete).count }
    var elapsedSeconds: Int { elapsedSeconds(at: now) }
    var completionData: WorkoutCompletionData? {
        guard let finishedAt else { return nil }
        if let serverCompletionData { return serverCompletionData }
        return makeLocalCompletionData(at: finishedAt)
    }

    var restSecondsRemaining: Int {
        guard isResting, let restEndsAt else { return 0 }
        return max(0, Int(ceil(restEndsAt.timeIntervalSince(now))))
    }

    var activeRestEndsAt: Date? { restEndsAt }

    func synchronizeRestTimer(endsAt: Date, durationSeconds: Int, at date: Date) {
        guard restEndsAt != nil, !isPaused else { return }
        now = date
        activeRestDurationSeconds = min(max(durationSeconds, 0), 600)
        restEndsAt = endsAt
    }

    func elapsedSeconds(at date: Date) -> Int {
        guard let startedAt else { return 0 }
        let endDate = finishedAt ?? pausedAt ?? date
        let activeDuration = endDate.timeIntervalSince(startedAt) - accumulatedPauseSeconds
        return max(0, Int(activeDuration.rounded(.down)))
    }

    func start(at date: Date = Date()) {
        guard !hasStarted, !isFinished else { return }
        startedAt = date
        now = date
    }

    @discardableResult
    func refreshClock(at date: Date) -> Bool {
        now = date
        let didRestEnd = !isPaused && restEndsAt.map { date >= $0 } == true
        if didRestEnd {
            self.restEndsAt = nil
            activeRestDurationSeconds = 0
            isServerManagedRest = false
        }
        return didRestEnd
    }

    func updateWeight(_ weight: Double, exerciseIndex: Int, setIndex: Int) {
        guard hasStarted,
              !isPaused,
              !isFinished,
              !isSubmittingWorkoutAction,
              !isPendingServerSet(exerciseIndex: exerciseIndex, setIndex: setIndex),
              plan.exercises.indices.contains(exerciseIndex),
              plan.exercises[exerciseIndex].sets.indices.contains(setIndex) else { return }
        plan.exercises[exerciseIndex].sets[setIndex].weightKilograms = min(max(weight, 0), 999)
        notice = nil
    }

    func updateRepetitions(_ repetitions: Int, exerciseIndex: Int, setIndex: Int) {
        guard hasStarted,
              !isPaused,
              !isFinished,
              !isSubmittingWorkoutAction,
              !isPendingServerSet(exerciseIndex: exerciseIndex, setIndex: setIndex),
              plan.exercises.indices.contains(exerciseIndex),
              plan.exercises[exerciseIndex].sets.indices.contains(setIndex) else { return }
        plan.exercises[exerciseIndex].sets[setIndex].repetitions = min(max(repetitions, 0), 999)
        notice = nil
    }

    func addSet(to exerciseIndex: Int) {
        guard canAddSet(to: exerciseIndex),
              plan.exercises[exerciseIndex].appendSetCopyingLast() else { return }
        notice = nil
    }

    func removeSet(from exerciseIndex: Int) {
        guard canEditSetCount(of: exerciseIndex),
              plan.exercises[exerciseIndex].removeLastPendingSet() else { return }
        notice = nil
    }

    func toggleSetCompletion(exerciseIndex: Int, setIndex: Int, at date: Date? = nil) {
        guard hasStarted,
              !isPaused,
              !isFinished,
              serverWorkoutID == nil,
              plan.exercises.indices.contains(exerciseIndex),
              plan.exercises[exerciseIndex].sets.indices.contains(setIndex) else { return }

        if plan.exercises[exerciseIndex].sets[setIndex].isCompleted {
            plan.exercises[exerciseIndex].sets[setIndex].isCompleted = false
            restEndsAt = nil
            activeRestDurationSeconds = 0
            return
        }

        markSetCompleted(exerciseIndex: exerciseIndex, setIndex: setIndex, at: date)
    }

    func markSetCompleted(
        exerciseIndex: Int,
        setIndex: Int,
        at date: Date?,
        startsLocalRest: Bool = true
    ) {
        guard plan.exercises.indices.contains(exerciseIndex),
              plan.exercises[exerciseIndex].sets.indices.contains(setIndex),
              !plan.exercises[exerciseIndex].sets[setIndex].isCompleted else { return }
        plan.exercises[exerciseIndex].sets[setIndex].isCompleted = true
        notice = nil

        guard startsLocalRest else {
            restEndsAt = nil
            activeRestDurationSeconds = 0
            isServerManagedRest = false
            return
        }

        let hasMoreSets = plan.exercises[exerciseIndex].sets.contains { !$0.isCompleted }
        if hasMoreSets, let date {
            now = date
            activeRestDurationSeconds = min(max(plan.exercises[exerciseIndex].restDurationSeconds, 0), 600)
            restEndsAt = date.addingTimeInterval(TimeInterval(activeRestDurationSeconds))
        } else if hasMoreSets {
            activeRestDurationSeconds = min(max(plan.exercises[exerciseIndex].restDurationSeconds, 0), 600)
            restEndsAt = now.addingTimeInterval(TimeInterval(activeRestDurationSeconds))
        } else {
            restEndsAt = nil
            activeRestDurationSeconds = 0
        }
        isServerManagedRest = false
    }

    func skipRest() {
        restEndsAt = nil
        activeRestDurationSeconds = 0
        isServerManagedRest = false
    }

    func extendRest(by seconds: Int) {
        guard seconds > 0, isResting, let restEndsAt else { return }
        let updatedDuration = min(activeRestDurationSeconds + seconds, 600)
        let addedDuration = updatedDuration - activeRestDurationSeconds
        guard addedDuration > 0 else { return }
        activeRestDurationSeconds = updatedDuration
        self.restEndsAt = restEndsAt.addingTimeInterval(TimeInterval(addedDuration))
    }
}

struct PendingWorkoutCompletion: Equatable {
    let workoutID: String
    let request: CompleteWorkoutRequest
    let completedAt: Date
}

extension WorkoutSessionViewModel {
    func previousRecordError(for exerciseID: String) -> String? {
        previousRecordErrors[exerciseID]
    }

    func isLoadingPreviousRecord(for exerciseID: String) -> Bool {
        loadingPreviousRecordExerciseIDs.contains(exerciseID)
    }

    func loadPreviousRecord(for exerciseID: String) async {
        guard let previousRecordService,
              plan.exercises.contains(where: { $0.id == exerciseID }),
              !loadingPreviousRecordExerciseIDs.contains(exerciseID) else { return }

        loadingPreviousRecordExerciseIDs.insert(exerciseID)
        defer { loadingPreviousRecordExerciseIDs.remove(exerciseID) }

        do {
            let response = try await previousRecordService.fetchPreviousRecord(for: exerciseID)
            guard response.exerciseId == exerciseID,
                  let exerciseIndex = plan.exercises.firstIndex(where: { $0.id == exerciseID }) else {
                throw APIClientError.invalidResponse
            }

            let previousRecord = WorkoutSessionPreviousRecord(response: response)
            if response.hasPreviousRecord, previousRecord == nil {
                throw APIClientError.invalidResponse
            }

            plan.exercises[exerciseIndex].usesSampleHistory = false
            plan.exercises[exerciseIndex].previousRecord = previousRecord
            previousRecordErrors.removeValue(forKey: exerciseID)
        } catch {
            guard !Task.isCancelled else { return }
            if let clientError = error as? APIClientError,
               case let .server(_, detail) = clientError {
                previousRecordErrors[exerciseID] = detail.message
            } else {
                previousRecordErrors[exerciseID] = "이전 기록을 불러오지 못했어요."
            }
        }
    }
}
