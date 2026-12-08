import SwiftUI

struct HomeGrowthCard: View {
    let inventory: BarbellCustomizationViewModel
    let growthViewModel: GrowthViewModel
    let rewardNotice: String
    var serverStage: String?
    /// 서버 성장 값을 받았거나 받을 필요가 없을 때 true. 그 전에는 로컬 값이라 단계 상승 연출을 하지 않는다.
    var isGrowthSettled = true
    let onOpenGrowth: () -> Void
    let onNewItem: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 홈에서 마지막으로 보여 준 성장 단계. -1이면 처음 보는 것이라 연출 없이 현재 단계를 보여 준다.
    @AppStorage("home.lastSeenGrowthStage") private var lastSeenStageIndex = -1
    @State private var displayedStageIndex: Int?
    @State private var isShowingStageUp = false

    /// 접근성 큰 글씨에서는 카드 높이를 내용에 맞추고 STAGE와 배너를 세로로 쌓는다.
    private var usesAccessibleLayout: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        VStack(spacing: 12) {
            stageRow
            Button(action: onOpenGrowth) {
                VStack(spacing: 12) {
                    equipment
                    HomeGrowthSummaryView(
                        growth: growthViewModel.growth,
                        nextPlateProgress: growthViewModel.nextPlateProgress,
                        progress: growthViewModel.progress
                    )
                }
            }
            .buttonStyle(.gymupPressable)
            .accessibilityIdentifier("home.growth")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 18)
        .frame(height: usesAccessibleLayout ? nil : 318)
        .background(GymupColors.surface, in: RoundedRectangle(cornerRadius: 20))
    }

    @ViewBuilder
    private var stageRow: some View {
        if usesAccessibleLayout {
            VStack(alignment: .leading, spacing: 8) {
                stageLabel
                newItemButton
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack {
                stageLabel
                Spacer(minLength: 6)
                newItemButton
            }
        }
    }

    private var stageLabel: some View {
        Text(stageTitle)
            .font(GymupTypography.label)
            .tracking(0.17)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(GymupColors.brandText)
    }

    @ViewBuilder
    private var newItemButton: some View {
        if inventory.hasNewItem {
            Button(action: onNewItem) { newItemBanner }
                .buttonStyle(.gymupPressable)
        }
    }

    private var stageTitle: String {
        guard let serverStage, !serverStage.isEmpty else { return growthViewModel.stageTitle }
        return "STAGE · \(serverStage)"
    }

    private var newItemBanner: some View {
        HStack(spacing: 10) {
            Image("H1IconSparkle")
                .resizable()
                .frame(width: 16, height: 16)
            Text(rewardNotice)
                .font(GymupTypography.uiMedium)
                .tracking(-0.09)
                .lineLimit(usesAccessibleLayout ? nil : 1)
                // 좁은 화면에서 STAGE 문구와 한 줄에 놓일 때 말줄임 대신 글자를 조금 줄인다.
                .minimumScaleFactor(0.8)
            Image("H1IconChevronRight")
                .resizable()
                .frame(width: 16, height: 16)
        }
        .foregroundStyle(GymupColors.primaryText)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(GymupColors.brandSubtle, in: RoundedRectangle(cornerRadius: 14))
    }

    private var equipment: some View {
        // 단계 상승 연출 중에만 displayedStageIndex를 쓰고, 그 밖에는 위 STAGE 문구와 같은 값을 따른다.
        let stageIndex = isGrowthSettled ? (displayedStageIndex ?? growthViewModel.currentStageIndex)
            : growthViewModel.currentStageIndex
        let weight = growthViewModel.stages.indices.contains(stageIndex)
            ? growthViewModel.stages[stageIndex].weight
            : growthViewModel.barbellWeight
        return VStack(spacing: 0) {
            HomeStageBarbell(stageIndex: stageIndex, usesBlackPlates: inventory.equippedPlateID == .blackPlate)
                .frame(width: 300, height: 150)
                .overlay(alignment: .top) {
                    if isShowingStageUp {
                        Text("STAGE UP")
                            .font(GymupTypography.label)
                            .tracking(0.6)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(GymupColors.accent, in: Capsule())
                            .transition(.scale(scale: 0.6).combined(with: .opacity))
                    }
                }
            Text("\(weight) KG")
                .font(GymupTypography.display)
                .lineSpacing(-1)
                .foregroundStyle(GymupColors.primaryText)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity)
        .task(id: StageRevealKey(stage: growthViewModel.currentStageIndex, isSettled: isGrowthSettled)) {
            guard isGrowthSettled else { return }
            await revealStageUpIfNeeded()
        }
    }

    /// 마지막으로 본 단계보다 올라 있으면 이전 바벨을 잠깐 보여 준 뒤 새 원판이 붙는 모습을 보여 준다.
    private func revealStageUpIfNeeded() async {
        let current = growthViewModel.currentStageIndex
        let previous = lastSeenStageIndex
        lastSeenStageIndex = current
        guard previous >= 0, current > previous, !reduceMotion else {
            displayedStageIndex = current
            return
        }
        displayedStageIndex = previous
        try? await Task.sleep(for: .milliseconds(600))
        guard !Task.isCancelled else { displayedStageIndex = current; return }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) {
            displayedStageIndex = current
            isShowingStageUp = true
        }
        GymupHaptics.play(.reward)
        try? await Task.sleep(for: .seconds(2.4))
        withAnimation(GymupMotion.standard) { isShowingStageUp = false }
    }
}

private struct StageRevealKey: Equatable {
    let stage: Int
    let isSettled: Bool
}
