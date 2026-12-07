import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

struct WorkoutRestLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutRestActivityAttributes.self) { context in
            WorkoutRestLockScreenView(state: context.state, activityID: context.attributes.sessionID)
                .activityBackgroundTint(Color(red: 11 / 255, green: 11 / 255, blue: 13 / 255))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                // 타이머 Text는 가능한 폭을 모두 차지하므로 center에 두면 leading·trailing이 밀려 사라진다.
                // 그래서 타이머는 leading에 고정 폭으로 두고, 모서리가 둥근 섬 안쪽으로 여백을 준다.
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("REST")
                            .font(.custom("Archivo-SemiBold", size: 10))
                            .foregroundStyle(WorkoutLiveColors.brandText)
                        Text(timerInterval: context.state.restStartedAt...context.state.restEndsAt, countsDown: true, showsHours: false)
                            .font(.custom("BarlowCondensed-Bold", size: 28))
                            .foregroundStyle(WorkoutLiveColors.primary)
                            .monospacedDigit()
                            .frame(width: 64, alignment: .leading)
                    }
                    .padding(.leading, 8)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(context.state.exerciseIndex) / \(context.state.totalExerciseCount)")
                            .font(.custom("GothicA1-Medium", size: 11))
                            .foregroundStyle(WorkoutLiveColors.secondary)
                        Text(nextSetText(context.state))
                            .font(.custom("BarlowCondensed-ExtraBold", size: 17))
                            .foregroundStyle(WorkoutLiveColors.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .padding(.trailing, 8)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(context.state.exerciseName)
                            .font(.custom("GothicA1-Medium", size: 12))
                            .foregroundStyle(WorkoutLiveColors.secondary)
                            .lineLimit(1)
                        ProgressView(timerInterval: context.state.restStartedAt...context.state.restEndsAt, countsDown: false) {
                            EmptyView()
                        } currentValueLabel: {
                            EmptyView()
                        }
                        .tint(WorkoutLiveColors.brand)
                    }
                    .padding(.horizontal, 8)
                }
            } compactLeading: {
                Image(systemName: "timer")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WorkoutLiveColors.brand)
            } compactTrailing: {
                Text(timerInterval: context.state.restStartedAt...context.state.restEndsAt, countsDown: true, showsHours: false)
                    .font(.custom("BarlowCondensed-Bold", size: 13))
                    .foregroundStyle(WorkoutLiveColors.brandText)
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
                    .frame(width: 32, alignment: .trailing)
            } minimal: {
                Image(systemName: "timer")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WorkoutLiveColors.brand)
            }
            .keylineTint(WorkoutLiveColors.brand)
        }
    }
}

private struct WorkoutRestLockScreenView: View {
    let state: WorkoutRestActivityAttributes.ContentState
    let activityID: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("REST · \(state.routineName)")
                    .font(.custom("Archivo-SemiBold", size: 10))
                    .tracking(0.17)
                    .foregroundStyle(WorkoutLiveColors.brandText)
                Spacer()
                Text("\(state.exerciseIndex) / \(state.totalExerciseCount)")
                    .font(.custom("GothicA1-Medium", size: 11))
                    .foregroundStyle(WorkoutLiveColors.secondary)
            }

            HStack(alignment: .bottom) {
                Text(timerInterval: state.restStartedAt...state.restEndsAt, countsDown: true, showsHours: false)
                    .font(.custom("BarlowCondensed-Black", size: 40))
                    .foregroundStyle(WorkoutLiveColors.primary)
                    .monospacedDigit()
                    .frame(width: 105, alignment: .leading)

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 2) {
                    Text("NEXT")
                        .font(.custom("Archivo-SemiBold", size: 10))
                        .tracking(0.17)
                        .foregroundStyle(WorkoutLiveColors.secondary)
                    Text(nextSetText(state))
                        .font(.custom("BarlowCondensed-ExtraBold", size: 18))
                        .foregroundStyle(WorkoutLiveColors.primary)
                }
            }

            ProgressView(timerInterval: state.restStartedAt...state.restEndsAt, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .tint(WorkoutLiveColors.brand)

            HStack(spacing: 8) {
                Button(intent: WorkoutRestTimerIntent(activityID: activityID, shouldSkip: false)) {
                    Text("+15초")
                        .font(.custom("GothicA1-Bold", size: 13))
                        .foregroundStyle(WorkoutLiveColors.primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(WorkoutLiveColors.elevated, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(state.restDurationSeconds >= 600)
                Button(intent: WorkoutRestTimerIntent(activityID: activityID, shouldSkip: true)) {
                    Text("건너뛰기")
                        .font(.custom("GothicA1-Bold", size: 13))
                        .foregroundStyle(WorkoutLiveColors.primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .overlay(Capsule().strokeBorder(WorkoutLiveColors.border, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(WorkoutLiveColors.canvas.opacity(0.94), in: RoundedRectangle(cornerRadius: 24))
    }
}

private enum WorkoutLiveColors {
    static let canvas = Color(red: 11 / 255, green: 11 / 255, blue: 13 / 255)
    static let elevated = Color(red: 31 / 255, green: 31 / 255, blue: 36 / 255)
    static let border = Color(red: 58 / 255, green: 58 / 255, blue: 66 / 255)
    static let primary = Color.white
    static let secondary = Color(red: 161 / 255, green: 161 / 255, blue: 170 / 255)
    static let brand = Color(red: 1, green: 0.07, blue: 0.09)
    static let brandText = Color(red: 1, green: 0.42, blue: 0.43)
}

private func nextSetText(_ state: WorkoutRestActivityAttributes.ContentState) -> String {
    let weight = state.nextSetWeightKilograms.formatted(.number.precision(.fractionLength(0...1)))
    let unit = state.nextSetIsTimed == true ? "초" : ""
    return "\(weight) KG × \(state.nextSetRepetitions)\(unit)"
}
