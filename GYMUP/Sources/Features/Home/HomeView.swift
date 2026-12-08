import SwiftUI

private enum HomeRoute: Hashable {
    case growth, weeklyGoal, level, customization, goalHistory
}

struct HomeView: View {
    let onOpenRoutines: () -> Void
    let onDetailRouteChanged: (Bool) -> Void
    private let historyStore: HistoryStore?
    private let routineStore: RoutineStore?
    private let activeGoalProgressService: ActiveGoalProgressReading?
    @Bindable private var levelViewModel: LevelViewModel
    @Bindable private var weeklyStreakViewModel: WeeklyStreakViewModel
    @Bindable private var currentWeeklyGoalViewModel: CurrentWeeklyGoalViewModel
    @State private var viewModel = HomeViewModel()
    @State private var avatarViewModel: AvatarAPIViewModel
    @State private var goalStore = GoalStore.shared
    private var growthViewModel: GrowthViewModel {
        GrowthViewModel(
            historyStore: historyStore,
            goalSettings: goalStore.settings,
            serverGrowth: avatarViewModel.avatar?.growth
        )
    }
    private var progress: WorkoutProgress { WorkoutProgress(records: historyStore?.records ?? [], goal: weeklyGoal) }
    @AppStorage("onboarding.completed") private var onboardingCompleted = false
    @AppStorage("onboarding.frequency") private var onboardingFrequency = 3
    @Bindable private var inventory: BarbellCustomizationViewModel
    @State private var path: [HomeRoute] = []
    @State private var isNewItemPresented = false
    @State private var shouldOpenCustomization = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// 접근성 큰 글씨에서는 고정 높이와 가로 배치를 풀어 글자가 겹치거나 잘리지 않게 한다.
    private var usesAccessibleLayout: Bool { dynamicTypeSize.isAccessibilitySize }

    @MainActor
    init(
        onOpenRoutines: @escaping () -> Void,
        inventory: BarbellCustomizationViewModel,
        historyStore: HistoryStore? = nil,
        routineStore: RoutineStore? = nil,
        levelViewModel: LevelViewModel? = nil,
        weeklyStreakViewModel: WeeklyStreakViewModel? = nil,
        currentWeeklyGoalViewModel: CurrentWeeklyGoalViewModel? = nil,
        activeGoalProgressService: ActiveGoalProgressReading? = nil,
        avatarService: AvatarReading? = nil,
        onDetailRouteChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self.onOpenRoutines = onOpenRoutines
        self.inventory = inventory
        self.historyStore = historyStore
        self.routineStore = routineStore
        self.activeGoalProgressService = activeGoalProgressService
        _levelViewModel = Bindable(wrappedValue: levelViewModel ?? LevelViewModel())
        _weeklyStreakViewModel = Bindable(wrappedValue: weeklyStreakViewModel ?? WeeklyStreakViewModel())
        _currentWeeklyGoalViewModel = Bindable(wrappedValue: currentWeeklyGoalViewModel ?? CurrentWeeklyGoalViewModel())
        _avatarViewModel = State(initialValue: AvatarAPIViewModel(service: avatarService))
        self.onDetailRouteChanged = onDetailRouteChanged
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    header
                        .frame(height: usesAccessibleLayout ? nil : 56)
                    avatarStatus
                    VStack(spacing: 16) {
                        growthCard
                        statistics
                        todayRoutine
                    }
                }
                .padding(.horizontal, 20)
                // 상태 표시줄과 날짜·제목이 붙어 보이지 않게 띄운다.
                .padding(.top, 12)
                // 탭 화면의 NavigationStack 안 스크롤에는 탭바 inset이 전달되지 않는다.
                // 작은 화면(iPhone SE)에서 오늘의 루틴 카드가 탭바에 가려지지 않도록 탭바 높이만큼 더 띄운다.
                .padding(.bottom, usesAccessibleLayout ? 120 : MainTabView.tabBarHeight(isAccessibilitySize: false) + 24)
            }
            .background(GymupColors.canvas.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: HomeRoute.self, destination: destination)
        }
        .overlay {
            if isNewItemPresented {
                Color.black.opacity(0.7).ignoresSafeArea().allowsHitTesting(false)
            }
        }
        .sheet(isPresented: $isNewItemPresented, onDismiss: finishUnlockPresentation) {
            NewItemUnlockView(onEquip: equipNewItem, onLater: { isNewItemPresented = false })
                .presentationDetents([.height(409)])
                .presentationDragIndicator(.hidden)
                .presentationCornerRadius(28)
                .presentationBackground(GymupColors.surface)
        }
        .onChange(of: path) { _, newPath in
            onDetailRouteChanged(!newPath.isEmpty)
        }
        .onAppear { onDetailRouteChanged(!path.isEmpty) }
        .task {
            await levelViewModel.loadIfNeeded()
            await weeklyStreakViewModel.loadIfNeeded()
            await currentWeeklyGoalViewModel.loadIfNeeded()
            await avatarViewModel.loadAvatar()
        }
    }
}

extension HomeView {
    @ViewBuilder
    private var avatarStatus: some View {
        if avatarViewModel.isAvailable,
           avatarViewModel.isLoadingAvatar || avatarViewModel.avatarErrorMessage != nil {
            let layout = usesAccessibleLayout
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: GymupSpacing.small))
                : AnyLayout(HStackLayout(spacing: GymupSpacing.small))
            layout {
                if avatarViewModel.isLoadingAvatar {
                    ProgressView().controlSize(.small).tint(GymupColors.accent)
                    Text("아바타 정보를 불러오고 있어요.")
                        .font(GymupTypography.caption)
                        .foregroundStyle(GymupColors.secondaryText)
                }
                if let errorMessage = avatarViewModel.avatarErrorMessage {
                    Text(errorMessage)
                        .font(GymupTypography.caption)
                        .foregroundStyle(GymupColors.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    if !usesAccessibleLayout {
                        Spacer(minLength: 4)
                    }
                    Button("다시 시도") {
                        Task { await avatarViewModel.loadAvatar() }
                    }
                    .font(GymupTypography.caption)
                    .foregroundStyle(GymupColors.accent)
                    .disabled(avatarViewModel.isLoadingAvatar)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("home.avatar.status")
        }
    }

    @ViewBuilder
    private var header: some View {
        if usesAccessibleLayout {
            VStack(alignment: .leading, spacing: 8) {
                headerTitle
                levelBadge
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
        } else {
            HStack(alignment: .bottom) {
                headerTitle
                Spacer()
                levelBadge
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var headerTitle: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(viewModel.dateTitle)
                .font(GymupTypography.homeDate)
                .foregroundStyle(GymupColors.secondaryText)
            Text("오늘도 한 단계 위로")
                .font(GymupTypography.homeTitle)
                .tracking(-0.43)
                .foregroundStyle(GymupColors.primaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var levelBadge: some View {
        NavigationLink(value: HomeRoute.level) {
            HStack(spacing: 6) {
                Image("H1IconZap")
                    .resizable()
                    .frame(width: 14, height: 14)
                Text((avatarViewModel.avatar?.level ?? levelViewModel.level).map { "LV.\($0)" } ?? "LV.—")
                    .font(GymupTypography.number)
                    .tracking(0.13)
                    .foregroundStyle(GymupColors.primaryText)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(red: 0.12, green: 0.12, blue: 0.14), in: Capsule())
        }
        .buttonStyle(.gymupPressable)
    }

    private var growthCard: some View {
        HomeGrowthCard(
            inventory: inventory,
            growthViewModel: growthViewModel,
            rewardNotice: viewModel.rewardNotice,
            serverStage: avatarViewModel.avatar?.stage,
            // 요청이 실패한 동안은 로컬 값이라 확정으로 보지 않는다. 그래야 재시도 성공 때 가짜 단계 상승이 뜨지 않는다.
            isGrowthSettled: !avatarViewModel.isAvailable || avatarViewModel.avatar != nil,
            onOpenGrowth: { path.append(.growth) },
            onNewItem: { isNewItemPresented = true }
        )
    }

    private var statistics: some View {
        let layout = usesAccessibleLayout ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            NavigationLink(value: HomeRoute.weeklyGoal) {
                statistic(
                    icon: "H1IconCalendar",
                    value: "\(weeklyCount)/\(weeklyGoal)",
                    title: "이번 주 운동"
                )
            }
            NavigationLink(value: HomeRoute.weeklyGoal) {
                statistic(icon: "H1IconFlame", value: "\(displayedCurrentStreak)주", title: "Streak")
            }
            NavigationLink(value: HomeRoute.level) {
                statistic(
                    icon: "H1IconZap",
                    value: levelViewModel.experience.map { $0.formatted() } ?? "—",
                    title: "XP"
                )
            }
        }
        .buttonStyle(.gymupPressable)
        .frame(height: usesAccessibleLayout ? nil : 91)
    }

    private func statistic(icon: String, value: String, title: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(icon)
                .resizable()
                .frame(width: 18, height: 18)
            Text(value)
                .font(GymupTypography.metric)
                .tracking(0.13)
                .foregroundStyle(GymupColors.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(title)
                .font(GymupTypography.uiCaption)
                .foregroundStyle(GymupColors.secondaryText)
                .lineLimit(usesAccessibleLayout ? nil : 1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(GymupColors.surface, in: RoundedRectangle(cornerRadius: 16))
    }

    private var displayedCurrentStreak: String {
        if let serverValue = weeklyStreakViewModel.response?.currentStreak {
            return String(serverValue)
        }
        return weeklyStreakViewModel.usesServer ? "—" : String(progress.streakWeeks)
    }

    private var todayRoutine: some View {
        HomeTodayRoutineCard(
            routineName: routineStore?.routines.first(where: { !$0.isEmpty })?.name ?? "루틴 만들기",
            onStart: onOpenRoutines
        )
    }

    @ViewBuilder
    private func destination(for route: HomeRoute) -> some View {
        switch route {
        case .growth:
            GrowthView(
                onNavigationStateChanged: { _ in },
                onOpenHistory: { path.append(.goalHistory) },
                historyStore: historyStore,
                progressService: activeGoalProgressService,
                avatarViewModel: avatarViewModel
            )
        case .weeklyGoal:
            WeeklyGoalView(onNavigationStateChanged: { _ in }, onChangeGoal: { path.append(.goalHistory) },
                           goal: weeklyGoal, records: historyStore?.records ?? [],
                           weeklyStreakViewModel: weeklyStreakViewModel,
                           currentWeeklyGoalViewModel: currentWeeklyGoalViewModel)
        case .level:
            LevelView(onNavigationStateChanged: { _ in }, viewModel: levelViewModel)
        case .goalHistory:
            ProfileGoalHistoryView(historyStore: historyStore ?? HistoryStore())
        case .customization:
            BarbellCustomizationView(
                viewModel: inventory,
                avatarViewModel: avatarViewModel,
                onNavigationStateChanged: { _ in },
                onOpenNewItem: { isNewItemPresented = true }
            )
        }
    }

    private func equipNewItem() {
        guard inventory.equipPlate(.blackPlate) else { return }
        shouldOpenCustomization = true
        isNewItemPresented = false
    }

    private func finishUnlockPresentation() {
        guard shouldOpenCustomization else { return }
        shouldOpenCustomization = false
        if path.last != .customization { path.append(.customization) }
    }
}

#Preview {
    HomeView(onOpenRoutines: {}, inventory: BarbellCustomizationViewModel())
}

private extension HomeView {
    var weeklyGoal: Int {
        if let serverGoal = avatarViewModel.avatar?.weeklyGoal, (1...7).contains(serverGoal) {
            return serverGoal
        }
        return onboardingCompleted ? min(max(onboardingFrequency, 1), 7) : viewModel.weeklyWorkoutGoal
    }

    var weeklyRecords: [WorkoutRecord]? {
        onboardingCompleted ? historyStore?.recordsInCurrentWeek() : nil
    }

    var weeklyCount: Int { weeklyRecords?.count ?? viewModel.weeklyWorkoutCount }

}
