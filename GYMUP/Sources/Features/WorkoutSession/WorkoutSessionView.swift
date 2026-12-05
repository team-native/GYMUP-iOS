import Combine
import SwiftUI
import UIKit

struct WorkoutSessionView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.scenePhase) var scenePhase
    @State var viewModel: WorkoutSessionViewModel
    @State var settings = WorkoutSettings.shared
    @State var didSaveHistoryRecord = false
    let historyStore: HistoryStore
    @State var isConfirmingFinish = false
    /// 오운완 사진 시트. 데이터가 있을 때만 띄워 빈 시트가 뜨지 않게 한다.
    @State var workoutPhotoPresentation: WorkoutPhotoPresentation?
    @State var isShowingPlaylist = false
    @State var isShowingRestFinishedAlert = false
    @State var guideIndex = 0
    @State var isShowingCurrentGuide = false
    @State var isShowingFirstExercisePrompt = false
    @State var promptedExerciseIDs: Set<String> = []
    @State var isShowingWorkoutProcessing = false
    @State var isShowingServerActionError = false
    @State var isShowingWeightInput = false
    @State var weightInputSetIndex: Int?
    @State var liveActivitySessionID = UUID().uuidString

    let clock = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    @MainActor
    init(routineID: String, historyStore: HistoryStore) {
        let exerciseReadService = Self.makePreviousRecordService()
        _viewModel = State(
            initialValue: WorkoutSessionViewModel(
                routineID: routineID,
                historyStore: historyStore,
                previousRecordService: exerciseReadService,
                exerciseGuidanceService: exerciseReadService
            )
        )
        self.historyStore = historyStore
    }

    @MainActor
    init(
        plan: WorkoutSessionPlan,
        historyStore: HistoryStore,
        serverWorkoutID: String? = nil,
        startedAt: Date = .now,
        serverWorkoutVersion: Int? = nil
    ) {
        let exerciseReadService = Self.makePreviousRecordService()
        _viewModel = State(
            initialValue: WorkoutSessionViewModel(
                plan: plan,
                startedAt: startedAt,
                historyStore: historyStore,
                previousRecordService: exerciseReadService,
                exerciseGuidanceService: exerciseReadService,
                serverWorkoutID: serverWorkoutID,
                serverWorkoutVersion: serverWorkoutVersion,
                progressService: serverWorkoutID == nil ? nil : Self.makeProgressService(),
                nextSetService: serverWorkoutID == nil ? nil : Self.makeWorkoutReadService(),
                completionService: serverWorkoutID == nil ? nil : Self.makeCompletionService(),
                rewardService: serverWorkoutID == nil ? nil : Self.makeWorkoutRewardService()
            )
        )
        self.historyStore = historyStore
    }

    var body: some View {
        workoutStateChanges
    }
}

#Preview {
    NavigationStack {
        WorkoutSessionView(routineID: "upper-a", historyStore: HistoryStore())
    }
    .preferredColorScheme(.dark)
}
