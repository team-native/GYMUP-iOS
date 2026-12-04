import SwiftUI

struct HomeGrowthCard: View {
    let inventory: BarbellCustomizationViewModel
    let growthViewModel: GrowthViewModel
    let rewardNotice: String
    var serverStage: String?
    let onOpenGrowth: () -> Void
    let onNewItem: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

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
        VStack(spacing: 0) {
            Image(inventory.equippedPlateID == .blackPlate ? "H6Equipment" : "H1Equipment")
                .resizable()
                .scaledToFit()
                .frame(width: 300, height: 150)
            Text("\(growthViewModel.barbellWeight) KG")
                .font(GymupTypography.display)
                .lineSpacing(-1)
                .foregroundStyle(GymupColors.primaryText)
        }
        .frame(maxWidth: .infinity)
    }
}
