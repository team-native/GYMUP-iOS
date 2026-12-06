import SwiftUI
import UIKit

/// 화면이 떠 있는 동안 창(window)에 탭 인식기를 달아, 입력칸·버튼 밖을 누르면 키보드를 내린다.
/// `cancelsTouchesInView = false`라 원래 탭은 그대로 전달되고, 화면이 사라지면 인식기를 뗀다.
struct KeyboardDismissTapInstaller: UIViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> InstallerView {
        let view = InstallerView()
        view.coordinator = context.coordinator
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ uiView: InstallerView, context: Context) {}

    static func dismantleUIView(_ uiView: InstallerView, coordinator: Coordinator) {
        coordinator.detach()
    }

    final class InstallerView: UIView {
        weak var coordinator: Coordinator?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if let window {
                coordinator?.attach(to: window)
            } else {
                coordinator?.detach()
            }
        }
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        private var recognizer: UITapGestureRecognizer?
        private weak var responderBeforeTap: UIResponder?

        func attach(to window: UIWindow) {
            guard recognizer?.view !== window else { return }
            detach()
            let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
            tap.cancelsTouchesInView = false
            tap.delegate = self
            window.addGestureRecognizer(tap)
            recognizer = tap
        }

        func detach() {
            if let recognizer {
                recognizer.view?.removeGestureRecognizer(recognizer)
            }
            recognizer = nil
        }

        @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
            // SwiftUI 입력칸은 UIKit 텍스트 뷰보다 누를 수 있는 영역이 넓어서, 탭 위치만으로는 입력칸인지 알 수 없다.
            // 탭이 처리된 다음 순간에 포커스가 다른 칸으로 옮겨 갔으면 그대로 두고, 그대로면 키보드를 내린다.
            let window = recognizer.view
            DispatchQueue.main.async { [weak self] in
                guard let self, let current = UIResponder.currentFirstResponder else { return }
                guard current === self.responderBeforeTap else { return }
                window?.endEditing(true)
            }
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            // 입력칸·버튼 같은 컨트롤을 누른 경우는 그 동작을 그대로 두고 키보드도 유지한다.
            var view = touch.view
            while let current = view {
                if current is UIControl || current is UITextInput { return false }
                view = current.superview
            }
            responderBeforeTap = UIResponder.currentFirstResponder
            return responderBeforeTap != nil
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }
    }
}

@MainActor
private extension UIResponder {
    private static weak var capturedFirstResponder: UIResponder?

    /// 지금 키보드를 잡고 있는 응답자. `to: nil`로 보낸 액션은 첫 응답자가 받는다는 점을 이용한다.
    static var currentFirstResponder: UIResponder? {
        capturedFirstResponder = nil
        UIApplication.shared.sendAction(#selector(captureFirstResponder), to: nil, from: nil, for: nil)
        return capturedFirstResponder
    }

    @objc func captureFirstResponder() {
        UIResponder.capturedFirstResponder = self
    }
}
