import SwiftUI

struct WorkoutPlateCalculatorSheet: View {
    let target: Double
    /// 원판을 바꿔 만든 총중량을 다음 세트 무게로 적용한다. nil이면 적용 버튼을 숨긴다.
    var onApply: ((Double) -> Void)?
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: WorkoutPlateCalculatorViewModel

    init(target: Double, onApply: ((Double) -> Void)? = nil) {
        self.target = target
        self.onApply = onApply
        let service: WorkoutPlateCalculating? = AppNetworking.makePlateCalculatorService()
        _viewModel = State(initialValue: WorkoutPlateCalculatorViewModel(target: target, service: service))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                HStack {
                    Text("원판 계산").font(GymupTypography.homeTitle)
                    Spacer()
                    Text("V2").font(GymupTypography.label)
                        .foregroundStyle(GymupColors.secondaryText)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(GymupColors.elevatedSurface, in: Capsule())
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(weight(target)).font(GymupTypography.routineTitle)
                    Text("KG 목표").font(GymupTypography.uiStrong).foregroundStyle(GymupColors.secondaryText)
                }
                // 지금 끼운 원판대로 그린다. +/−로 바꾸면 그림도 같이 바뀐다.
                WorkoutBarbellPreview(plateCounts: viewModel.plateCounts)
                    .frame(maxWidth: 320).frame(height: 120)
                    .frame(maxWidth: .infinity)
                row("바", "20 kg")
                if !viewModel.hasEditedPlates {
                    row("추천 조합 (한쪽)", plateDescription)
                    if let response = viewModel.response, !response.achievable {
                        row("목표보다 부족", "\(weight(response.remainder)) kg")
                    }
                }
                WorkoutPlateEditor(viewModel: viewModel)
                totalRow
                calculationFeedback
                if let onApply {
                    Button {
                        onApply(viewModel.editedTotal)
                        GymupHaptics.play(.selection)
                        dismiss()
                    } label: {
                        Text("이 무게로 적용 · \(weight(viewModel.editedTotal)) kg")
                            .font(GymupTypography.sectionTitle)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity).frame(height: 50)
                            .background(GymupColors.accent, in: Capsule())
                    }
                    .buttonStyle(.gymupPressable)
                    .disabled(abs(viewModel.editedTotal - target) < 0.001)
                    .opacity(abs(viewModel.editedTotal - target) < 0.001 ? 0.4 : 1)
                    .accessibilityIdentifier("workout.plate.apply")
                }
                Button("닫기") { dismiss() }
                    .font(GymupTypography.sectionTitle)
                    .foregroundStyle(GymupColors.primaryText)
                    .frame(maxWidth: .infinity).frame(height: 50)
                    .background(GymupColors.elevatedSurface, in: Capsule())
                    .accessibilityIdentifier("workout.plate.close")
            }
            .foregroundStyle(GymupColors.primaryText)
            .padding(.horizontal, 20).padding(.top, 28).padding(.bottom, 24)
        }
        .background(GymupColors.surface.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationCornerRadius(28)
        .presentationDragIndicator(.visible)
        .task { await viewModel.calculateIfAvailable() }
    }

    /// 지금 끼운 원판 기준 총중량과 목표와의 차이.
    private var totalRow: some View {
        let difference = viewModel.editedTotal - target
        let differenceText = abs(difference) < 0.001
            ? "목표와 같음"
            : "목표 대비 \(difference > 0 ? "+" : "−")\(weight(abs(difference))) kg"
        return HStack(alignment: .firstTextBaseline) {
            Text("총중량").font(GymupTypography.uiMedium).foregroundStyle(GymupColors.secondaryText)
            Spacer(minLength: 10)
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(weight(viewModel.editedTotal)) kg")
                    .font(GymupTypography.display)
                    .contentTransition(.numericText())
                    .accessibilityIdentifier("workout.plate.total")
                Text(differenceText)
                    .font(GymupTypography.uiCaption)
                    .foregroundStyle(abs(difference) < 0.001 ? GymupColors.tertiaryText : GymupColors.brandText)
            }
        }
        .padding(.vertical, 12)
    }

    private var plateDescription: String {
        guard let response = viewModel.response else {
            return viewModel.isCalculating ? "계산 중..." : "계산 불가"
        }
        guard !response.eachSide.isEmpty else { return "원판 없음" }
        return response.eachSide
            .sorted { $0.weight > $1.weight }
            .map { plate in
                let count = plate.count > 1 ? " × \(plate.count)" : ""
                return "\(weight(plate.weight)) kg\(count)"
            }
            .joined(separator: " + ")
    }

    @ViewBuilder
    private var calculationFeedback: some View {
        if viewModel.isCalculating {
            HStack(spacing: 8) {
                ProgressView()
                    .tint(GymupColors.brandText)
                    .accessibilityHidden(true)
                Text("가장 가까운 조합을 확인하고 있어요.")
                    .font(GymupTypography.uiMedium)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(GymupColors.secondaryText)
            .accessibilityElement(children: .combine)
        } else if let errorMessage = viewModel.serverErrorMessage {
            VStack(alignment: .leading, spacing: 4) {
                Label {
                    Text(errorMessage)
                        .font(GymupTypography.uiMedium)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "exclamationmark.circle.fill")
                        .accessibilityHidden(true)
                }
                .foregroundStyle(GymupColors.accent)
                .accessibilityIdentifier("workout.plate.serverError")

                if viewModel.canRetry {
                    Button {
                        Task { await viewModel.retry() }
                    } label: {
                        Text("다시 시도")
                            .font(GymupTypography.uiBold)
                            .foregroundStyle(GymupColors.brandText)
                            .frame(minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.gymupPressable)
                    .accessibilityLabel("원판 계산 다시 시도")
                    .accessibilityHint("같은 목표 중량으로 서버에 다시 요청합니다")
                    .accessibilityIdentifier("workout.plate.retry")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else if viewModel.response == nil {
            Text(viewModel.isValidTarget
                 ? "정확한 조합을 만들 수 없어요. 2.5kg 단위로 조정해 주세요."
                 : "20kg 이상, 999kg 이하 중량을 입력해 주세요.")
                .font(GymupTypography.uiMedium)
                .foregroundStyle(GymupColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func weight(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)))
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(GymupTypography.uiMedium).foregroundStyle(GymupColors.secondaryText)
            Spacer(minLength: 10)
            Text(value).font(GymupTypography.uiStrong).multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) { GymupColors.border.frame(height: 1) }
    }
}
