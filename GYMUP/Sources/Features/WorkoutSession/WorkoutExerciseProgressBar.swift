import SwiftUI

/// 운동 화면 위쪽의 운동 진행 바. 운동 하나가 한 칸이다.
/// 끝낸 운동 칸은 꽉 차고, 지금 하는 운동 칸은 끝낸 세트 수만큼 빨간색이 차오른다.
/// 세트를 끝내거나 다음 운동으로 넘어갈 때 부드럽게 차오른다(동작 줄이기에서는 짧게 바뀐다).
struct WorkoutExerciseProgressBar: View {
    let exerciseIndex: Int
    let totalExerciseCount: Int
    let completedSetCount: Int
    let totalSetCount: Int

    /// 세트를 하나도 안 끝냈어도 지금 칸이 어디인지 보이도록 조금은 채워 둔다.
    static let minimumActiveFill = 0.12

    private var segmentCount: Int { max(totalExerciseCount, 1) }
    private var activeIndex: Int { min(max(exerciseIndex, 0), segmentCount - 1) }

    var activeFill: Double {
        guard totalSetCount > 0 else { return Self.minimumActiveFill }
        let fraction = Double(min(completedSetCount, totalSetCount)) / Double(totalSetCount)
        return max(fraction, Self.minimumActiveFill)
    }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<segmentCount, id: \.self) { index in
                segment(fill: fill(for: index), color: index < activeIndex ? GymupColors.secondaryText : GymupColors.accent)
            }
        }
        .animation(GymupMotion.progress, value: activeIndex)
        .animation(GymupMotion.progress, value: activeFill)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "운동 진행 \(activeIndex + 1)/\(totalExerciseCount), 세트 \(min(completedSetCount, totalSetCount))/\(totalSetCount) 완료"
        )
        .accessibilityIdentifier("workout.train.progress")
    }

    private func fill(for index: Int) -> Double {
        if index < activeIndex { return 1 }
        if index == activeIndex { return activeFill }
        return 0
    }

    private func segment(fill: Double, color: Color) -> some View {
        Capsule()
            .fill(GymupColors.overlay)
            .overlay(alignment: .leading) {
                GeometryReader { geometry in
                    Capsule()
                        .fill(color)
                        .frame(width: geometry.size.width * fill)
                }
            }
            .clipShape(Capsule())
            .frame(maxWidth: .infinity)
            .frame(height: 3)
    }
}
