import UIKit

/// 앱에서 진동 피드백을 주는 순간. 화면은 의미만 고르고, 세기는 여기서 한 번에 정한다.
enum GymupHapticEvent: CaseIterable {
    /// 탭·세그먼트처럼 선택지가 바뀜
    case selection
    /// 세트 하나를 완료함
    case setCompleted
    /// 휴식 시간이 끝남
    case restFinished
    /// 마지막 세트까지 마치고 운동을 끝냄
    case workoutCompleted
    /// 레벨업·단계 상승·원판 해금 같은 보상을 받음
    case reward
    /// 서버 요청 실패처럼 사용자가 다시 시도해야 함
    case error

    var feedback: GymupHapticFeedback {
        switch self {
        case .selection: .selection
        case .setCompleted: .impact(.medium)
        case .restFinished: .notification(.success)
        case .workoutCompleted: .impact(.heavy)
        case .reward: .notification(.success)
        case .error: .notification(.error)
        }
    }
}

/// UIKit 피드백 생성기 종류와 세기.
enum GymupHapticFeedback: Equatable {
    case selection
    case impact(UIImpactFeedbackGenerator.FeedbackStyle)
    case notification(UINotificationFeedbackGenerator.FeedbackType)
}

@MainActor
enum GymupHaptics {
    /// 마이페이지의 '햅틱' 설정을 따른다.
    static func play(_ event: GymupHapticEvent) {
        play(event, isEnabled: WorkoutSettings.shared.preferences.hapticsEnabled, perform: perform)
    }

    /// 설정이 꺼져 있으면 아무것도 하지 않는다. 테스트에서 실제 진동 대신 `perform`을 바꿔 확인한다.
    static func play(
        _ event: GymupHapticEvent,
        isEnabled: Bool,
        perform: (GymupHapticFeedback) -> Void
    ) {
        guard isEnabled else { return }
        perform(event.feedback)
    }

    private static func perform(_ feedback: GymupHapticFeedback) {
        switch feedback {
        case .selection:
            UISelectionFeedbackGenerator().selectionChanged()
        case .impact(let style):
            UIImpactFeedbackGenerator(style: style).impactOccurred()
        case .notification(let type):
            UINotificationFeedbackGenerator().notificationOccurred(type)
        }
    }
}
