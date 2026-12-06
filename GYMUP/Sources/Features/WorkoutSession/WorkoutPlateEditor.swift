import SwiftUI

/// 원판 종류마다 한쪽 개수를 +/−로 바꾸는 목록. 한 장을 바꾸면 양쪽에 같이 끼우므로 총중량은 두 배만큼 바뀐다.
struct WorkoutPlateEditor: View {
    let viewModel: WorkoutPlateCalculatorViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("한쪽 원판")
                    .font(GymupTypography.uiMedium)
                    .foregroundStyle(GymupColors.secondaryText)
                Spacer()
                Text("양쪽에 같이 끼워요")
                    .font(GymupTypography.uiCaption)
                    .foregroundStyle(GymupColors.tertiaryText)
            }
            .padding(.bottom, 4)
            ForEach(WorkoutPlateCalculator.plates, id: \.self) { plate in
                plateRow(plate)
            }
        }
    }

    private func plateRow(_ plate: Double) -> some View {
        let count = viewModel.count(of: plate)
        return HStack(spacing: 12) {
            Text("\(weight(plate)) kg")
                .font(GymupTypography.uiStrong)
                .foregroundStyle(count > 0 ? GymupColors.primaryText : GymupColors.tertiaryText)
            Spacer()
            stepButton(systemName: "minus", plate: plate, delta: -1)
            Text("\(count)")
                .font(GymupTypography.metric)
                .monospacedDigit()
                .foregroundStyle(count > 0 ? GymupColors.primaryText : GymupColors.tertiaryText)
                .frame(minWidth: 24)
                .contentTransition(.numericText())
                .accessibilityHidden(true)
            stepButton(systemName: "plus", plate: plate, delta: 1)
        }
        .frame(minHeight: 48)
        .overlay(alignment: .bottom) { GymupColors.border.frame(height: 1) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(weight(plate))킬로그램 원판 한쪽 \(count)개")
    }

    private func stepButton(systemName: String, plate: Double, delta: Int) -> some View {
        Button {
            withAnimation(GymupMotion.standard) { viewModel.adjust(plate, by: delta) }
            GymupHaptics.play(.selection)
        } label: {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(GymupColors.primaryText)
                .frame(width: 36, height: 36)
                .background(GymupColors.elevatedSurface, in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.gymupPressable)
        .disabled(!viewModel.canAdjust(plate, by: delta))
        .opacity(viewModel.canAdjust(plate, by: delta) ? 1 : 0.35)
        .accessibilityLabel("\(weight(plate))킬로그램 원판 \(delta > 0 ? "추가" : "빼기")")
        .accessibilityIdentifier("workout.plate.\(weight(plate)).\(delta > 0 ? "add" : "remove")")
    }

    private func weight(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)))
    }
}
