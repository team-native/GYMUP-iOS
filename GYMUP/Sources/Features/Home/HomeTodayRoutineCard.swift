import SwiftUI

/// 홈 화면의 오늘의 루틴 카드. 기본 글씨에서는 디자인 좌표를 그대로 쓰고,
/// 접근성 큰 글씨에서는 글자가 잘리지 않도록 세로로 쌓고 카드 높이를 내용에 맞춘다.
struct HomeTodayRoutineCard: View {
    let routineName: String
    let onStart: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: onStart) {
            if dynamicTypeSize.isAccessibilitySize {
                accessibleLayout
            } else {
                standardLayout
            }
        }
        .buttonStyle(.gymupPressable)
        .accessibilityIdentifier("home.todayRoutine")
    }

    private var standardLayout: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topLeading) {
                background
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .clipped()
                VStack(alignment: .leading, spacing: 0) {
                    caption
                    title
                }
                .position(x: 83, y: 80)
                Text("시작")
                    .font(GymupTypography.uiBold)
                    .foregroundStyle(.white)
                    .frame(width: 54, height: 34)
                    .background(GymupColors.accent, in: Capsule())
                    .position(x: geometry.size.width - 44, y: 93)
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .frame(height: 132)
    }

    private var accessibleLayout: some View {
        VStack(alignment: .leading, spacing: 12) {
            caption
            title
                .fixedSize(horizontal: false, vertical: true)
            Text("시작")
                .font(GymupTypography.uiBold)
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
                .background(GymupColors.accent, in: Capsule())
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 132, alignment: .bottomLeading)
        .background { background }
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var caption: some View {
        Text("오늘의 루틴")
            .font(GymupTypography.uiCaption)
            .foregroundStyle(GymupColors.secondaryText)
    }

    private var title: some View {
        Text(routineName)
            .font(GymupTypography.display)
            .foregroundStyle(GymupColors.primaryText)
    }

    private var background: some View {
        ZStack {
            Image("H1RoutinePhoto")
                .resizable()
                .scaledToFill()
            LinearGradient(
                colors: [.clear, GymupColors.canvas.opacity(0.9)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }
}
