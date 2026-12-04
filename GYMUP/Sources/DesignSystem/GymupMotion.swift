import SwiftUI
import UIKit

/// 앱 전체에서 같은 속도와 곡선을 쓰도록 모아 둔 애니메이션 값.
/// '동작 줄이기'가 켜져 있으면 이동·확대 대신 짧은 페이드로 바꾼다.
enum GymupMotion {
    enum Duration {
        /// 버튼 누름, 작은 토글처럼 즉각 반응해야 하는 변화
        static let quick: Double = 0.16
        /// 시트·오버레이 표시, 탭·단계 전환 같은 화면 안 상태 변화
        static let standard: Double = 0.24
        /// 진행 막대, 점수처럼 값이 차오르는 변화
        static let progress: Double = 0.6
    }

    static var isReduceMotionEnabled: Bool { UIAccessibility.isReduceMotionEnabled }

    static var quick: Animation { .easeOut(duration: Duration.quick) }

    static var standard: Animation { .easeInOut(duration: Duration.standard) }

    static var progress: Animation {
        isReduceMotionEnabled
            ? .easeInOut(duration: Duration.quick)
            : .spring(response: Duration.progress, dampingFraction: 0.86)
    }
}

extension AnyTransition {
    /// 아래에서 올라오는 시트·오버레이. 동작 줄이기에서는 페이드만 한다.
    static var gymupBottomSheet: AnyTransition {
        GymupMotion.isReduceMotionEnabled ? .opacity : .move(edge: .bottom).combined(with: .opacity)
    }

    /// 로딩에서 내용으로, 빈 상태에서 목록으로 바뀌는 전환.
    static var gymupContent: AnyTransition {
        GymupMotion.isReduceMotionEnabled
            ? .opacity
            : .opacity.combined(with: .offset(y: 8))
    }

    /// 온보딩처럼 앞뒤로 넘어가는 단계 전환.
    static func gymupStep(forward: Bool) -> AnyTransition {
        guard !GymupMotion.isReduceMotionEnabled else { return .opacity }
        return .asymmetric(
            insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)
        )
    }
}

/// 누르는 동안 살짝 줄어들고 흐려지는 공통 버튼 스타일.
struct GymupPressableButtonStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        GymupPressableLabel(configuration: configuration, pressedScale: pressedScale)
    }
}

private struct GymupPressableLabel: View {
    let configuration: ButtonStyleConfiguration
    let pressedScale: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let isPressed = configuration.isPressed && isEnabled
        configuration.label
            .scaleEffect(isPressed && !reduceMotion ? pressedScale : 1)
            .opacity(isPressed ? 0.82 : 1)
            .animation(GymupMotion.quick, value: isPressed)
    }
}

extension ButtonStyle where Self == GymupPressableButtonStyle {
    static var gymupPressable: GymupPressableButtonStyle { GymupPressableButtonStyle() }
}
