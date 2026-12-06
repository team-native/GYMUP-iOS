import ActivityKit
import AppIntents
import Foundation

/// 잠금화면·다이내믹 아일랜드의 +15초 / 건너뛰기 버튼.
/// LiveActivityIntent의 perform은 앱 프로세스에서 실행되므로 앱과 위젯 확장 두 타깃에 모두 포함한다.
/// 여기서는 Live Activity 상태만 바꾸고, 서버 휴식 API 반영은 앱의 휴식 tick(`handleRestTick`)이 맡는다.
struct WorkoutRestTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "운동 휴식 타이머 조정"
    static var openAppWhenRun = false
    static var isDiscoverable = false

    @Parameter(title: "활동 식별자") var activityID: String
    @Parameter(title: "휴식 건너뛰기") var shouldSkip: Bool

    static let extensionSeconds = 15
    static let maximumRestSeconds = 600

    init() {
        activityID = ""
        shouldSkip = false
    }

    init(activityID: String, shouldSkip: Bool) {
        self.activityID = activityID
        self.shouldSkip = shouldSkip
    }

    func perform() async throws -> some IntentResult {
        guard let activity = Activity<WorkoutRestActivityAttributes>.activities.first(
            where: { $0.attributes.sessionID == activityID }
        ) else { return .result() }

        var state = activity.content.state
        if shouldSkip {
            state.restEndsAt = .now
            state.isSkipped = true
            await activity.update(ActivityContent(state: state, staleDate: .now))
        } else {
            let updatedDuration = min(state.restDurationSeconds + Self.extensionSeconds, Self.maximumRestSeconds)
            let addedSeconds = updatedDuration - state.restDurationSeconds
            guard addedSeconds > 0 else { return .result() }
            state.restEndsAt = state.restEndsAt.addingTimeInterval(TimeInterval(addedSeconds))
            state.restDurationSeconds = updatedDuration
            await activity.update(ActivityContent(state: state, staleDate: state.restEndsAt))
        }
        return .result()
    }
}
