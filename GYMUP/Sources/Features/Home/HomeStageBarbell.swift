import SwiftUI

/// 홈 성장 카드의 바벨. 성장 단계마다 원판이 하나씩 늘어난다(EMPTY BAR는 빈 바).
/// 원판 구성과 크기는 디자인의 단계별 바벨(H2Equipment*, 96×48 기준)을 따른다.
struct HomeStageBarbell: View {
    /// 0(EMPTY BAR) ~ 5(PEAK).
    let stageIndex: Int
    /// 블랙 원판을 장착하면 단계 상위 원판(빨강)을 블랙으로 그린다.
    var usesBlackPlates = false

    private static let shaftColor = Color(red: 0.48, green: 0.48, blue: 0.52)
    private static let sleeveColor = Color(red: 0.77, green: 0.77, blue: 0.80)

    var body: some View {
        GeometryReader { proxy in
            let unit = proxy.size.width / 96
            ZStack {
                RoundedRectangle(cornerRadius: 0.9 * unit)
                    .fill(Self.shaftColor)
                    .frame(width: 92.4 * unit, height: 3.6 * unit)
                HStack(spacing: 0) {
                    sleeve(plates: platesFromCollar.reversed(), unit: unit, alignment: .trailing)
                    collar(unit: unit)
                    Color.clear.frame(width: 47.4 * unit)
                    collar(unit: unit)
                    sleeve(plates: platesFromCollar, unit: unit, alignment: .leading)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .aspectRatio(2, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel(platesFromCollar.isEmpty ? "원판 없는 빈 바" : "원판 \(platesFromCollar.count)장을 끼운 바벨")
    }

    /// 칼라에서 바깥쪽 순서.
    private var platesFromCollar: [StagePlate] {
        let kinds: [StagePlate.Kind] = switch stageIndex {
        case ..<1: []
        case 1: [.light]
        case 2: [.medium]
        case 3: [.medium, .light]
        case 4: [.featured, .medium, .light]
        default: [.featured, .featured, .medium, .light]
        }
        // 같은 종류가 여러 장이면 순번으로 구분해, 단계가 오를 때 새 원판만 나타나게 한다.
        var seen: [StagePlate.Kind: Int] = [:]
        return kinds.map { kind in
            defer { seen[kind, default: 0] += 1 }
            return StagePlate(kind: kind, index: seen[kind, default: 0])
        }
    }

    private func sleeve(plates: [StagePlate], unit: CGFloat, alignment: Alignment) -> some View {
        ZStack(alignment: alignment) {
            RoundedRectangle(cornerRadius: 0.9 * unit)
                .fill(Self.sleeveColor)
                .frame(width: 20.4 * unit, height: 5.4 * unit)
            HStack(spacing: 0.3 * unit) {
                ForEach(plates) { plate in
                    plateShape(plate.kind, unit: unit)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                }
            }
        }
        .frame(width: 22.2 * unit, alignment: alignment)
    }

    private func collar(unit: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 0.6 * unit)
            .fill(Self.sleeveColor)
            .frame(width: 2.1 * unit, height: 8.4 * unit)
    }

    @ViewBuilder
    private func plateShape(_ kind: StagePlate.Kind, unit: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: 0.9 * unit)
        let size = kind.size
        if kind == .featured && usesBlackPlates {
            shape.fill(Color(red: 0.10, green: 0.10, blue: 0.12))
                .overlay(shape.strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
                .frame(width: size.width * unit, height: size.height * unit)
        } else {
            shape.fill(kind.color)
                .frame(width: size.width * unit, height: size.height * unit)
        }
    }
}

private struct StagePlate: Identifiable {
    enum Kind {
        case featured, medium, light

        var size: CGSize {
            switch self {
            case .featured: CGSize(width: 4.2, height: 39.6)
            case .medium: CGSize(width: 4.2, height: 34.8)
            case .light: CGSize(width: 3.3, height: 25.2)
            }
        }

        var color: Color {
            switch self {
            case .featured: GymupColors.accent
            case .medium: Color(red: 0.26, green: 0.23, blue: 0.23)
            case .light: Color(red: 0.37, green: 0.37, blue: 0.41)
            }
        }
    }

    let kind: Kind
    let index: Int
    var id: String { "\(kind)-\(index)" }
}

#Preview {
    VStack(spacing: 12) {
        ForEach(0..<6) { HomeStageBarbell(stageIndex: $0).frame(width: 240) }
        HomeStageBarbell(stageIndex: 5, usesBlackPlates: true).frame(width: 240)
    }
    .padding()
    .background(GymupColors.surface)
    .preferredColorScheme(.dark)
}
