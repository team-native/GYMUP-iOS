import SwiftUI
import UIKit

/// 홈 버튼이 있는 기기(iPhone SE 등)는 아래 안전 영역이 0이라 하단 고정 버튼이 화면 끝에 붙는다.
/// 그런 기기에서만 아래 여백을 더하고, 홈 인디케이터가 있는 기기에서는 기존 배치를 그대로 둔다.
enum GymupBottomEdge {
    static let homeButtonDevicePadding: CGFloat = 16

    @MainActor
    static var hasHomeIndicator: Bool {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
        let window = windows.first(where: \.isKeyWindow) ?? windows.first
        return (window?.safeAreaInsets.bottom ?? 0) > 0
    }
}

extension View {
    /// 하단 고정 버튼 영역에 붙인다. 홈 버튼 기기에서만 아래 여백을 준다.
    func gymupHomeButtonDeviceBottomPadding(_ length: CGFloat = GymupBottomEdge.homeButtonDevicePadding) -> some View {
        modifier(GymupHomeButtonDeviceBottomPadding(length: length))
    }
}

private struct GymupHomeButtonDeviceBottomPadding: ViewModifier {
    let length: CGFloat

    func body(content: Content) -> some View {
        content.padding(.bottom, GymupBottomEdge.hasHomeIndicator ? 0 : length)
    }
}
