import SwiftUI

struct HomeGrowthSummaryView: View {
    let growth: Int
    let nextPlateProgress: Int
    let progress: Double
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 12) {
            if dynamicTypeSize.isAccessibilitySize {
                // 접근성 큰 글씨에서는 점수와 다음 원판 안내를 세로로 쌓아 카드 밖으로 넘치지 않게 한다.
                VStack(alignment: .leading, spacing: 4) {
                    score
                    nextPlate
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    score
                    Spacer()
                    nextPlate
                }
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(GymupColors.overlay)
                    Capsule()
                        .fill(GymupColors.accent)
                        .frame(width: geometry.size.width * progress)
                }
                .animation(GymupMotion.progress, value: progress)
            }
            .frame(height: 6)
        }
    }

    private var score: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text("GROWTH")
                .font(GymupTypography.label)
                .tracking(0.17)
                .foregroundStyle(GymupColors.secondaryText)
            Text("\(growth)")
                .font(GymupTypography.metric)
                .contentTransition(.numericText(value: Double(growth)))
                .animation(GymupMotion.progress, value: growth)
                .tracking(0.13)
                .foregroundStyle(GymupColors.primaryText)
            Text("/100")
                .font(GymupTypography.uiMedium)
                .foregroundStyle(GymupColors.tertiaryText)
        }
    }

    private var nextPlate: some View {
        // 0이면 더 붙일 원판이 없는 최고 단계다.
        Text(nextPlateProgress > 0 ? "다음 원판까지 \(nextPlateProgress)" : "최고 단계 달성")
            .font(GymupTypography.uiCaption)
            .foregroundStyle(GymupColors.secondaryText)
    }
}
