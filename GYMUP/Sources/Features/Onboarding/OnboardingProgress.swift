import SwiftUI

/// 온보딩 상단 진행 바(4칸) 계산.
enum OnboardingProgress {
    static let totalSteps = 4
    /// 두 줄 온보딩 제목(GothicA1 20pt)이 붙어 보이지 않게 하는 줄 간격
    static let titleLineSpacing: CGFloat = 6

    /// 온보딩 흐름 단계(2: 환영, 3~6: 질문, 7: 목표 생성, 8: 알림)를 채워진 칸 수로 바꾼다.
    static func filledSteps(forFlowStep flowStep: Int) -> Int {
        min(max(flowStep - 2, 0), totalSteps)
    }

    /// `filled`칸만큼 찼을 때 `index`번째 칸이 채워진 비율(0~1). 소수 값이면 칸이 부분적으로 찬다.
    static func fillFraction(forSegment index: Int, filled: Double) -> Double {
        min(max(filled - Double(index), 0), 1)
    }
}

extension EnvironmentValues {
    /// 직전 단계에서 채워져 있던 칸 수. 새 단계 화면은 이 값에서 현재 칸까지 차오른다.
    @Entry var onboardingProgressStart: Int?
}
