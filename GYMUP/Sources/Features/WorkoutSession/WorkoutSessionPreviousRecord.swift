import Foundation

struct WorkoutSessionPreviousRecord: Equatable {
    let weightKilograms: Double
    let repetitions: Int
    let setIndex: Int
    let performedAtLabel: String
    /// 지난 세션의 세트 번호(1부터) → "60 × 8". 서버가 `sets`를 주면 세트마다, 아니면 대표 세트 하나만 들어 있다.
    let performancesBySetNumber: [Int: String]

    init?(response: PreviousExerciseRecordResponse) {
        guard response.hasPreviousRecord,
              let weight = response.weight,
              let reps = response.reps,
              let setIndex = response.setIndex,
              let performedAt = response.performedAt else { return nil }
        weightKilograms = weight
        repetitions = reps
        self.setIndex = setIndex
        performedAtLabel = Self.dateLabel(from: performedAt)

        let sets = (response.sets ?? []).filter { $0.setIndex > 0 && $0.reps >= 0 && $0.weight >= 0 }
        let pairs = sets.isEmpty
            ? [(setIndex, Self.performanceText(weight: weight, reps: reps))]
            : sets.map { ($0.setIndex, Self.performanceText(weight: $0.weight, reps: $0.reps)) }
        performancesBySetNumber = Dictionary(pairs, uniquingKeysWith: { first, _ in first })
    }

    /// 세트 번호(1부터)에 해당하는 지난 기록. 없으면 nil이라 표에는 "—"가 보인다.
    func performance(forSetNumber setNumber: Int) -> String? {
        performancesBySetNumber[setNumber]
    }

    private static func performanceText(weight: Double, reps: Int) -> String {
        "\(weight.formatted(.number.precision(.fractionLength(0...1)))) × \(reps)"
    }

    var title: String {
        let weight = weightKilograms.formatted(.number.precision(.fractionLength(0...1)))
        return "이전 · \(performedAtLabel) \(weight)kg × \(repetitions)"
    }

    private static func dateLabel(from value: String) -> String {
        let options: [ISO8601DateFormatter.Options] = [
            [.withInternetDateTime, .withFractionalSeconds],
            [.withInternetDateTime]
        ]
        for formatOptions in options {
            let parser = ISO8601DateFormatter()
            parser.formatOptions = formatOptions
            guard let date = parser.date(from: value) else { continue }

            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "ko_KR")
            formatter.dateFormat = "M월 d일"
            return formatter.string(from: date)
        }
        return String(value.prefix(10))
    }
}
