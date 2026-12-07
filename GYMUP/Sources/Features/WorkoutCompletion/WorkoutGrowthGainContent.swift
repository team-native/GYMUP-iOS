import SwiftUI

/// 운동 완료 화면의 GROWTH 카드 내용. 성장도를 실제로 받는 느낌이 나도록
/// 게이지가 이전 값에서 새 값까지 차오르고, 숫자가 함께 올라간 뒤 +N 배지가 튀어나오며 진동한다.
/// 동작 줄이기 설정이면 애니메이션 없이 최종 값을 바로 보여 준다.
struct WorkoutGrowthGainContent: View {
    let previousGrowth: Int
    let growth: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shownGrowth: Int
    @State private var fill: Double
    @State private var isBadgeShown = false
    @State private var isGlowing = false

    init(previousGrowth: Int, growth: Int) {
        self.previousGrowth = previousGrowth
        self.growth = growth
        _shownGrowth = State(initialValue: previousGrowth)
        _fill = State(initialValue: Self.fraction(previousGrowth))
    }

    private var gained: Int { growth - previousGrowth }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("GROWTH")
                    .font(Font.custom("Archivo-SemiBold", size: 10, relativeTo: .caption))
                    .tracking(1.2)
                    .foregroundStyle(WorkoutCompletionColors.secondaryText)

                Text("\(previousGrowth) → \(shownGrowth)")
                    .font(Font.custom("BarlowCondensed-ExtraBold", size: 18, relativeTo: .title3))
                    .foregroundStyle(WorkoutCompletionColors.primaryText)
                    .contentTransition(.numericText(value: Double(shownGrowth)))

                Spacer(minLength: 8)

                Text("+\(gained)")
                    .font(Font.custom("Archivo-SemiBold", size: 12, relativeTo: .caption))
                    .foregroundStyle(WorkoutCompletionColors.red)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(WorkoutCompletionColors.red.opacity(0.14), in: Capsule())
                    .scaleEffect(isBadgeShown ? 1 : 0.4)
                    .opacity(isBadgeShown ? 1 : 0)
            }

            gauge
        }
        .task { await playGain() }
    }

    /// 이전 값까지는 기본 빨강, 이번에 받은 구간은 밝은 빨강으로 칠한다.
    /// +1처럼 아주 작게 올라도 보이도록 받은 구간은 최소 너비를 둔다.
    private var gauge: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let baseWidth = width * Self.fraction(previousGrowth)
            let rawWidth = fill > Self.fraction(previousGrowth)
                ? max(width * fill, baseWidth + Self.minimumGainWidth)
                : width * fill
            let fillWidth = min(rawWidth, width)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(WorkoutCompletionColors.elevatedSurface)

                Capsule()
                    .fill(WorkoutCompletionColors.red)
                    .frame(width: fillWidth)
                    .overlay(alignment: .leading) {
                        Rectangle()
                            .fill(Self.gainColor)
                            .frame(width: max(fillWidth - baseWidth, 0))
                            .offset(x: baseWidth)
                    }
                    .clipShape(Capsule())
                    .shadow(color: WorkoutCompletionColors.red.opacity(isGlowing ? 0.9 : 0), radius: 8)
            }
        }
        .frame(height: 7)
        .accessibilityHidden(true)
    }

    private func playGain() async {
        guard gained > 0, !reduceMotion else {
            showFinalState()
            return
        }
        // 화면이 뜨고 사용자가 카드를 볼 틈을 준 뒤 차오르기 시작한다.
        try? await Task.sleep(for: .milliseconds(450))
        guard !Task.isCancelled else { return }

        withAnimation(.easeOut(duration: Self.fillDuration)) {
            fill = Self.fraction(growth)
        }
        await countUp()
        guard !Task.isCancelled else { return }

        GymupHaptics.play(.reward)
        withAnimation(.spring(response: 0.38, dampingFraction: 0.55)) {
            isBadgeShown = true
        }
        withAnimation(.easeInOut(duration: 0.45).repeatCount(3, autoreverses: true)) {
            isGlowing = true
        }
        try? await Task.sleep(for: .milliseconds(1350))
        withAnimation(.easeOut(duration: 0.3)) { isGlowing = false }
    }

    /// 게이지가 차는 동안 숫자도 한 칸씩 올린다. 많이 오르면 한 번에 여러 칸씩 건너뛴다.
    private func countUp() async {
        let steps = min(gained, 20)
        let interval = Self.fillDuration / Double(steps)
        for step in 1...steps {
            try? await Task.sleep(for: .seconds(interval))
            guard !Task.isCancelled else { return }
            let value = step == steps ? growth : previousGrowth + gained * step / steps
            withAnimation(.snappy(duration: 0.2)) { shownGrowth = value }
        }
    }

    private func showFinalState() {
        fill = Self.fraction(growth)
        shownGrowth = growth
        isBadgeShown = true
    }

    private static let fillDuration = 0.9
    private static let minimumGainWidth: CGFloat = 8
    private static let gainColor = Color(red: 1, green: 0.42, blue: 0.43)

    private static func fraction(_ growth: Int) -> Double {
        min(max(Double(growth) / 100, 0), 1)
    }
}
