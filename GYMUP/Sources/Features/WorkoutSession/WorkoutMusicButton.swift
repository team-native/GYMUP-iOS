import SwiftUI

/// 운동 화면 상단의 음악 버튼. 아이콘만 있으면 무슨 버튼인지 알기 어려워 글자가 있는 강조 캡슐로 보여 주고,
/// 화면에 들어올 때 펄스를 두 번 퍼뜨려 눈길을 끈다. '동작 줄이기'가 켜져 있으면 펄스는 생략한다.
struct WorkoutMusicButton: View {
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image("R2IconMusic")
                    .renderingMode(.template)
                    .resizable()
                    .frame(width: 16, height: 16)
                Text("음악")
                    .font(GymupTypography.uiCaption.weight(.bold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(GymupColors.accent, in: Capsule())
            .background {
                Capsule()
                    .stroke(GymupColors.accent, lineWidth: 2)
                    .scaleEffect(pulse ? 1.35 : 1)
                    .opacity(pulse ? 0 : 0.8)
            }
            .frame(height: 44)
            .contentShape(Capsule())
        }
        .buttonStyle(.gymupPressable)
        .accessibilityLabel("음악")
        .accessibilityHint("이 루틴의 플레이리스트를 열어 재생합니다")
        .accessibilityIdentifier("workout.playlist")
        .task {
            guard !reduceMotion else { return }
            try? await Task.sleep(for: .milliseconds(400))
            withAnimation(.easeOut(duration: 1.1).repeatCount(2, autoreverses: false)) {
                pulse = true
            }
        }
    }
}
