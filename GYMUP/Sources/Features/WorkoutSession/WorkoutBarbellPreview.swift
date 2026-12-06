import SwiftUI

/// 원판 계산 화면의 바벨 그림. 한쪽에 끼운 원판을 무거운 것부터 칼라 쪽에 붙여 양쪽에 똑같이 그린다.
/// 원판이 많아 슬리브를 넘으면 두께를 함께 줄여 바 안에 들어가게 한다.
struct WorkoutBarbellPreview: View {
    /// 원판 무게별 한쪽 개수.
    let plateCounts: [Double: Int]

    private static let barHeight: CGFloat = 10
    private static let collarSize = CGSize(width: 6, height: 26)
    private static let plateGap: CGFloat = 1.5
    private static let barColor = Color(red: 0.78, green: 0.78, blue: 0.82)
    private static let shaftColor = Color(red: 0.46, green: 0.46, blue: 0.51)

    /// 칼라에서 바깥쪽 순서(무거운 원판이 안쪽).
    private var platesFromCollar: [PlateSlot] {
        WorkoutPlateCalculator.plates.flatMap { weight in
            (0..<plateCounts[weight, default: 0]).map { PlateSlot(weight: weight, index: $0) }
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let shaftWidth = width * 0.36
            let sleeveWidth = (width - shaftWidth) / 2 - Self.collarSize.width
            let plates = platesFromCollar
            let scale = thicknessScale(for: plates, sleeveWidth: sleeveWidth)

            ZStack {
                Capsule().fill(Self.barColor).frame(height: Self.barHeight)
                Rectangle().fill(Self.shaftColor).frame(width: shaftWidth, height: Self.barHeight - 2)

                HStack(spacing: 0) {
                    side(plates.reversed(), scale: scale)
                        .frame(width: sleeveWidth, alignment: .trailing)
                    collar
                    Color.clear.frame(width: shaftWidth)
                    collar
                    side(plates, scale: scale)
                        .frame(width: sleeveWidth, alignment: .leading)
                }
            }
            .frame(width: width, height: proxy.size.height)
        }
        .animation(GymupMotion.standard, value: plateCounts)
        .accessibilityElement()
        .accessibilityLabel(accessibilityDescription)
    }

    private var collar: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(Self.barColor)
            .frame(width: Self.collarSize.width, height: Self.collarSize.height)
    }

    private func side(_ plates: [PlateSlot], scale: CGFloat) -> some View {
        HStack(spacing: Self.plateGap * scale) {
            ForEach(plates) { slot in
                let style = PlateStyle(weight: slot.weight)
                RoundedRectangle(cornerRadius: 2.5)
                    .fill(style.color)
                    .frame(width: style.thickness * scale, height: style.height)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
    }

    /// 슬리브 끝에 여유를 조금 남기고, 넘치면 두께와 간격을 같은 비율로 줄인다.
    private func thicknessScale(for plates: [PlateSlot], sleeveWidth: CGFloat) -> CGFloat {
        let needed = plates.reduce(0) { $0 + PlateStyle(weight: $1.weight).thickness }
            + Self.plateGap * CGFloat(max(plates.count - 1, 0))
        let available = max(sleeveWidth - 8, 1)
        return needed > available ? available / needed : 1
    }

    private var accessibilityDescription: String {
        let parts = WorkoutPlateCalculator.plates.compactMap { weight -> String? in
            let count = plateCounts[weight, default: 0]
            guard count > 0 else { return nil }
            return "\(weight.formatted(.number.precision(.fractionLength(0...2))))킬로그램 \(count)개"
        }
        return parts.isEmpty ? "원판 없이 바만 있음" : "바벨 한쪽 원판: " + parts.joined(separator: ", ")
    }
}

private struct PlateSlot: Identifiable {
    let weight: Double
    let index: Int
    var id: String { "\(weight)-\(index)" }
}

/// 무거울수록 크고 두껍게 그린다. 색은 홈 화면 바벨과 맞췄다(25kg 빨강, 20kg 갈색, 나머지는 가벼울수록 밝은 회색).
private struct PlateStyle {
    let height: CGFloat
    let thickness: CGFloat
    let color: Color

    init(weight: Double) {
        switch weight {
        case 25: (height, thickness, color) = (112, 14, GymupColors.accent)
        case 20: (height, thickness, color) = (104, 12, Color(red: 0.27, green: 0.22, blue: 0.23))
        case 15: (height, thickness, color) = (92, 11, Color(red: 0.36, green: 0.36, blue: 0.41))
        case 10: (height, thickness, color) = (78, 10, Color(red: 0.47, green: 0.47, blue: 0.52))
        case 5: (height, thickness, color) = (60, 8, Color(red: 0.58, green: 0.58, blue: 0.62))
        case 2.5: (height, thickness, color) = (46, 6, Color(red: 0.68, green: 0.68, blue: 0.72))
        default: (height, thickness, color) = (38, 5, Color(red: 0.76, green: 0.76, blue: 0.80))
        }
    }
}

#Preview {
    WorkoutBarbellPreview(plateCounts: [25: 1, 10: 1, 2.5: 1])
        .frame(maxWidth: 320).frame(height: 120)
        .padding()
        .background(GymupColors.surface)
        .preferredColorScheme(.dark)
}
