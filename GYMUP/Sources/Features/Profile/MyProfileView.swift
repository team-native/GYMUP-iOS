import SwiftUI
import UserNotifications

struct MyProfileView: View {
    let onDetailRouteChanged: (Bool) -> Void
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Bindable private var levelViewModel: LevelViewModel
    @Bindable private var routineStore: RoutineStore
    private let routineService: RoutineAPIService?
    @State private var isLevelPresented = false
    @State private var isGoalHistoryPresented = false
    @State private var isGoalCreationPresented = false
    var historyStore: HistoryStore = HistoryStore()
    @State private var goalStore = GoalStore.shared
    private var goals: [ProfileGoalRecord] { goalStore.goals(historyStore: historyStore) }
    @State private var isNotificationSettingsPresented = false
    @State private var isPhotoPermissionsPresented = false
    @State private var settings = WorkoutSettings.shared
    @State private var restTimeViewModel: ProfileRestTimeViewModel
    @State private var notificationPermissionSnapshot: ProfileNotificationPermissionSnapshot?
    @State private var isNotificationPermissionPresented = false
    @State private var presentedSheet: ProfileSheetDestination?
    @State private var restTimeSheetDetent: PresentationDetent = .height(426)
    @State private var isPlaylistPresented = false
    @State private var isConfirmingSignOut = false
    @State private var isConfirmingAccountDeletion = false
    @State private var isDeletingAccount = false
    @State private var accountDeletionError: String?
    @Environment(AccountSessionModel.self) private var account: AccountSessionModel?

    @MainActor
    init(
        historyStore: HistoryStore? = nil,
        restTimeService: ProfileRestTimeUpdating? = nil,
        levelViewModel: LevelViewModel? = nil,
        routineStore: RoutineStore? = nil,
        routineService: RoutineAPIService? = nil,
        onDetailRouteChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self.historyStore = historyStore ?? HistoryStore()
        _restTimeViewModel = State(initialValue: ProfileRestTimeViewModel(service: restTimeService))
        _levelViewModel = Bindable(wrappedValue: levelViewModel ?? LevelViewModel())
        _routineStore = Bindable(wrappedValue: routineStore ?? RoutineStore())
        self.routineService = routineService
        self.onDetailRouteChanged = onDetailRouteChanged
    }

    private var profile: ProfileSummary {
        let settings = goalStore.settings
        let growth = GrowthViewModel(historyStore: historyStore, goalSettings: settings)
        let experienceTitles = ["처음", "입문", "중급", "숙련"]
        return ProfileSummary(
            level: levelViewModel.level, stage: growth.currentStage.title,
            focus: settings.map { "\(experienceTitles[$0.experience]) · \($0.purposes.joined(separator: " · "))" } ?? "목표를 설정해 주세요",
            workoutsPerWeek: settings?.frequency ?? 3, currentGoal: growth.goalTitle,
            goalDurationWeeks: settings?.weeks ?? 12, restTimeSummary: restTimeSummary,
            notificationSummary: notificationSummary, photoPermissionSummary: "오운완 사진 촬영 · 저장",
            stageIndex: growth.currentStageIndex, hasGoal: settings != nil
        )
    }

    private var currentGoal: ProfileGoalRecord {
        goals.first(where: \.isCurrent) ?? ProfileGoalRecord(type: .body, workoutsPerWeek: 3,
            durationWeeks: 12, period: "목표 설정 필요", growth: 0, completedWeeks: 0, isCurrent: true)
    }

    private var restTimeSummary: String {
        String(format: "%d:%02d", settings.restSeconds / 60, settings.restSeconds % 60)
    }

    private var notificationSummary: String {
        var items: [String] = []
        if settings.preferences.restTimerEnabled { items.append("휴식 종료") }
        if settings.preferences.hapticsEnabled { items.append("햅틱") }
        if settings.preferences.workoutReminderEnabled { items.append("리마인더") }
        return items.isEmpty ? "모든 알림 꺼짐" : items.joined(separator: " · ")
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 6) {
                HStack {
                    Text("마이")
                        .font(ProfileTypography.pageTitle)
                        .foregroundStyle(GymupColors.primaryText)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity)
                .frame(height: 48, alignment: .leading)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 15) {
                        ProfileLevelCard(
                            profile: profile,
                            level: levelViewModel.level,
                            action: { isLevelPresented = true },
                            onSetGoal: { isGoalCreationPresented = true }
                        )

                        if let notificationPermissionSnapshot,
                           notificationPermissionSnapshot.shouldShowPermissionBanner {
                            ProfileNotificationPermissionBanner(
                                authorization: notificationPermissionSnapshot.authorization,
                                onEnable: { isNotificationPermissionPresented = true }
                            )
                        }

                        ProfileGoalWorkoutSection(
                            goalSummary: currentGoalSummary,
                            restTimeSummary: restTimeSummary,
                            onGoal: { perform(.goals) },
                            onRestTime: { perform(.restTime) }
                        )
                        ProfilePermissionSection(
                            notificationSummary: notificationSummary,
                            photoPermissionSummary: profile.photoPermissionSummary,
                            onNotifications: { perform(.notifications) },
                            onPhotoAccess: { perform(.photoAccess) }
                        )
                        ProfilePlaylistSection { perform(.playlist) }
                        if account?.canSignOut == true {
                            ProfileAccountSection(
                                onSignOut: { isConfirmingSignOut = true },
                                onDeleteAccount: { isConfirmingAccountDeletion = true }
                            )
                            .disabled(isDeletingAccount)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(
                        .bottom,
                        MainTabView.tabBarHeight(isAccessibilitySize: dynamicTypeSize.isAccessibilitySize)
                            + GymupSpacing.xxLarge
                    )
                }
            }
            .background(ProfileOverviewColors.canvas)
            .toolbar(.hidden, for: .navigationBar)
            .confirmationDialog("로그아웃할까요?", isPresented: $isConfirmingSignOut, titleVisibility: .visible) {
                Button("로그아웃", role: .destructive) {
                    Task { await account?.signOut() }
                }
                Button("취소", role: .cancel) {}
            } message: {
                Text("이 기기에 저장된 운동 기록은 그대로 남아요.")
            }
            .confirmationDialog(
                "정말 탈퇴할까요?",
                isPresented: $isConfirmingAccountDeletion,
                titleVisibility: .visible
            ) {
                Button("탈퇴하기", role: .destructive) { deleteAccount() }
                Button("취소", role: .cancel) {}
            } message: {
                Text("계정과 서버에 저장된 운동 기록이 삭제되고 되돌릴 수 없어요.")
            }
            .alert(
                "탈퇴하지 못했어요",
                isPresented: Binding(
                    get: { accountDeletionError != nil },
                    set: { if !$0 { accountDeletionError = nil } }
                )
            ) {
                Button("확인", role: .cancel) {}
            } message: {
                Text(accountDeletionError ?? "")
            }
            .overlay {
                if isDeletingAccount {
                    ProgressView("탈퇴 처리 중")
                        .padding(GymupSpacing.large)
                        .background(GymupColors.surface, in: RoundedRectangle(cornerRadius: GymupRadius.medium))
                }
            }
            .navigationDestination(isPresented: $isLevelPresented) {
                LevelView(onNavigationStateChanged: { _ in }, viewModel: levelViewModel)
            }
            .navigationDestination(isPresented: $isGoalHistoryPresented) {
                ProfileGoalHistoryView(historyStore: historyStore)
            }
            .navigationDestination(isPresented: $isGoalCreationPresented) {
                ProfileGoalCreationView(workoutsPerWeek: goalStore.settings?.frequency ?? 3) { newGoal in
                    goalStore.start(newGoal, historyStore: historyStore)
                    isGoalCreationPresented = false
                }
            }
            .navigationDestination(isPresented: $isNotificationSettingsPresented) {
                ProfileNotificationSettingsView(
                    preferences: $settings.preferences,
                    schedule: $settings.schedule,
                    permissionSnapshot: $notificationPermissionSnapshot
                )
            }
            .navigationDestination(isPresented: $isNotificationPermissionPresented) {
                ProfileNotificationPermissionView(permissionSnapshot: $notificationPermissionSnapshot)
            }
            .navigationDestination(isPresented: $isPhotoPermissionsPresented) {
                ProfilePhotoPermissionView()
            }
            .navigationDestination(isPresented: $isPlaylistPresented) {
                ProfilePlaylistView(store: routineStore, routineService: routineService)
            }
            .sheet(item: $presentedSheet) { destination in
                sheet(for: destination)
                    .presentationDetents([.height(426), .large], selection: $restTimeSheetDetent)
                    .presentationDragIndicator(.visible)
            }
            .task {
                await levelViewModel.loadIfNeeded()
                await refreshNotificationPermissionStatus()
            }
            .onChange(of: scenePhase) { _, newPhase in
                guard newPhase == .active else { return }
                Task { await refreshNotificationPermissionStatus() }
            }
            .onChange(of: hasPresentedDetail) { _, isPresented in
                onDetailRouteChanged(isPresented)
            }
            .onAppear { onDetailRouteChanged(hasPresentedDetail) }
        }
    }

    @MainActor
    private func refreshNotificationPermissionStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationPermissionSnapshot = ProfileNotificationPermissionSnapshot(settings: settings)
        await self.settings.refreshReminders()
    }

    /// 성공하면 로그인 상태가 풀려 앱이 로그인 화면으로 바뀐다. 실패하면 이유를 알린다.
    private func deleteAccount() {
        guard let account, !isDeletingAccount else { return }
        isDeletingAccount = true
        Task {
            defer { isDeletingAccount = false }
            do {
                try await account.deleteAccount()
            } catch {
                accountDeletionError = AccountSessionModel.deleteAccountFailureMessage(for: error)
                GymupHaptics.play(.error)
            }
        }
    }
}

// 화면 이동·요약 문구 헬퍼. 본문 길이 제한 때문에 extension으로 뺐다.
extension MyProfileView {
    private var hasPresentedDetail: Bool {
        isLevelPresented
            || isGoalHistoryPresented
            || isGoalCreationPresented
            || isNotificationSettingsPresented
            || isPhotoPermissionsPresented
            || isNotificationPermissionPresented
            || isPlaylistPresented
            || presentedSheet != nil
    }

    private var currentGoalSummary: String {
        guard goalStore.settings != nil else { return "아직 목표가 없어요" }
        return "\(currentGoal.type.rawValue) · \(currentGoal.durationWeeks)주 · 주 \(currentGoal.workoutsPerWeek)회"
    }

    @ViewBuilder
    private func sheet(for destination: ProfileSheetDestination) -> some View {
        switch destination {
        case .restTime:
            ProfileRestTimeSheetView(selection: $settings.restSeconds, viewModel: restTimeViewModel)
        }
    }

    private func perform(_ action: ProfileAction) {
        switch action {
        case .goals:
            isGoalHistoryPresented = true
        case .restTime:
            presentedSheet = .restTime
        case .notifications:
            isNotificationSettingsPresented = true
        case .photoAccess:
            isPhotoPermissionsPresented = true
        case .playlist:
            isPlaylistPresented = true
        }
    }
}

#Preview {
    MyProfileView()
        .preferredColorScheme(.dark)
}
