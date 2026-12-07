import Foundation
import Observation

protocol WorkoutPlateCalculating {
    func calculate(_ request: PlateCalculatorRequest) async throws -> PlateCalculatorResponse
}

extension PlateCalculatorAPIService: WorkoutPlateCalculating {}

@Observable
@MainActor
final class WorkoutPlateCalculatorViewModel {
    let target: Double

    private let service: WorkoutPlateCalculating?
    private let request: PlateCalculatorRequest?
    private var didAttemptCalculation = false

    private(set) var response: PlateCalculatorResponse? {
        didSet { if !hasEditedPlates { plateCounts = Self.counts(from: response) } }
    }
    private(set) var isCalculating = false
    private(set) var serverErrorMessage: String?
    /// 한쪽에 끼우는 원판 종류별 개수. 처음엔 계산 결과를 따르고, 사용자가 +/−로 바꿀 수 있다.
    private(set) var plateCounts: [Double: Int] = [:]
    private(set) var hasEditedPlates = false

    static let maximumPlatesPerKind = 10

    init(target: Double, service: WorkoutPlateCalculating?) {
        self.target = target
        self.service = service
        request = Self.makeRequest(target: target)
        response = Self.localResponse(target: target)
        plateCounts = Self.counts(from: response)
    }

    /// 지금 끼운 원판 기준 총중량(바 + 양쪽 원판).
    var editedTotal: Double {
        WorkoutPlateCalculator.barWeight + 2 * plateCounts.reduce(0) { $0 + $1.key * Double($1.value) }
    }

    func count(of plate: Double) -> Int { plateCounts[plate, default: 0] }

    func canAdjust(_ plate: Double, by delta: Int) -> Bool {
        let next = count(of: plate) + delta
        guard next >= 0, next <= Self.maximumPlatesPerKind else { return false }
        return editedTotal + 2 * plate * Double(delta) <= 999
    }

    /// 원판을 한쪽에 하나 더 끼우거나 뺀다. 양쪽에 같이 적용되므로 총중량은 원판 무게의 두 배만큼 바뀐다.
    func adjust(_ plate: Double, by delta: Int) {
        guard canAdjust(plate, by: delta) else { return }
        hasEditedPlates = true
        plateCounts[plate] = count(of: plate) + delta
    }

    private static func counts(from response: PlateCalculatorResponse?) -> [Double: Int] {
        Dictionary(response?.eachSide.map { ($0.weight, $0.count) } ?? [], uniquingKeysWith: +)
    }

    var isValidTarget: Bool { request != nil }
    var canRetry: Bool { serverErrorMessage != nil && service != nil && request != nil }
    var canRequestServerResult: Bool { service != nil && request != nil }

    func calculateIfAvailable() async {
        guard !didAttemptCalculation else { return }
        await calculate()
    }

    func retry() async {
        guard canRetry else { return }
        await calculate()
    }

    private func calculate() async {
        guard !isCalculating,
              let service,
              let request
        else {
            return
        }

        didAttemptCalculation = true
        isCalculating = true
        serverErrorMessage = nil
        defer { isCalculating = false }

        do {
            response = try await service.calculate(request)
        } catch {
            serverErrorMessage = Self.errorMessage(for: error, hasLocalResult: response != nil)
        }
    }

    private static func makeRequest(target: Double) -> PlateCalculatorRequest? {
        guard target.isFinite,
              target >= WorkoutPlateCalculator.barWeight,
              target <= 999
        else {
            return nil
        }

        return PlateCalculatorRequest(
            targetWeight: target,
            barWeight: WorkoutPlateCalculator.barWeight,
            availablePlates: WorkoutPlateCalculator.plates.map(JSONValue.number)
        )
    }

    private static func localResponse(target: Double) -> PlateCalculatorResponse? {
        guard target.isFinite,
              target >= WorkoutPlateCalculator.barWeight,
              target <= 999
        else {
            return nil
        }

        let perSideUnits = (target - WorkoutPlateCalculator.barWeight) / 2 / 1.25
        let exactUnits = abs(perSideUnits - perSideUnits.rounded()) < 0.000_001
        let localTarget = exactUnits
            ? target
            : WorkoutPlateCalculator.barWeight + 2 * floor(perSideUnits) * 1.25
        guard let plates = WorkoutPlateCalculator.platesPerSide(for: localTarget) else { return nil }

        let groupedPlates = Dictionary(grouping: plates, by: \.self)
            .map { weight, plates in PlateWeightCount(weight: weight, count: plates.count) }
            .sorted { $0.weight > $1.weight }
        let actualWeight = WorkoutPlateCalculator.barWeight + 2 * plates.reduce(0, +)
        let remainder = max(target - actualWeight, 0)

        return PlateCalculatorResponse(
            achievable: remainder < 0.000_001,
            eachSide: groupedPlates,
            actualWeight: actualWeight,
            remainder: remainder
        )
    }

    private static func errorMessage(for error: Error, hasLocalResult: Bool) -> String {
        if case let APIClientError.server(_, detail) = error {
            return detail.userMessage
        }

        return hasLocalResult
            ? "연결이 원활하지 않아 기존 계산 결과를 보여드려요."
            : "계산 결과를 불러오지 못했어요. 다시 시도해 주세요."
    }
}
