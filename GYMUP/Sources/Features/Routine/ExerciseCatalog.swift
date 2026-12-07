import Foundation

/// 운동 추가 목록에 보여 줄 운동 종류와 운동 정보(부위·기구·자세 가이드·주의할 점).
/// 루틴에 담기면 `id`가 그대로 루틴 운동 ID가 되므로, 이미 쓰고 있는 ID는 바꾸지 않는다.
struct ExerciseCatalogEntry: Hashable {
    let id: String
    let name: String
    let englishName: String
    let equipment: String
    let category: String
    let muscles: [String]
    let setCount: Int
    let repetitions: Int
    let weight: Double
    let measure: RoutineExerciseMeasure
    let steps: [String]
    let tip: String
    let mistakes: [String]

    init(
        _ id: String, _ name: String, _ englishName: String, _ equipment: String, _ category: String,
        _ muscles: [String], sets: Int = 3, reps: Int, kg kilograms: Double, seconds: Bool = false,
        steps: [String], tip: String, mistakes: [String]
    ) {
        self.id = id
        self.name = name
        self.englishName = englishName
        self.equipment = equipment
        self.category = category
        self.muscles = muscles
        setCount = sets
        repetitions = reps
        weight = kilograms
        measure = seconds ? .seconds : .repetitions
        self.steps = steps
        self.tip = tip
        self.mistakes = mistakes
    }

    var imageAssetName: String {
        switch category {
        case "가슴": "R1RoutineUpper"
        case "등": "R1RoutineBack"
        case "하체": "R1RoutineLower"
        case "어깨": "ExerciseChalkPhoto"
        case "팔": "ExerciseInclinePhoto"
        default: "ExerciseHeroPhoto"
        }
    }

    /// 목록 두 번째 줄에 보여 줄 주 근육. 부위 이름과 같으면 다음 근육을 쓴다.
    var focusMuscle: String? {
        muscles.first { $0 != category }
    }

    func makeRoutineExercise(restSeconds: Int = 90) -> RoutineExercise {
        RoutineExercise(id: id, name: name, imageAssetName: imageAssetName, setCount: setCount,
                        repetitions: repetitions, weight: weight, restSeconds: restSeconds, measure: measure)
    }
}

enum ExerciseCatalog {
    static let categories = ["전체", "가슴", "등", "하체", "어깨", "팔", "복근", "유산소"]

    static let entries: [ExerciseCatalogEntry] = chest + back + lower + shoulders + arms + core + cardio

    private static let byID: [String: ExerciseCatalogEntry] = Dictionary(
        entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }
    )

    /// 세션 화면이 쓰는 별칭(bench-press 등)과 루틴 ID(bench 등)를 모두 받아 준다.
    static func entry(for id: String) -> ExerciseCatalogEntry? {
        if let entry = byID[id] { return entry }
        return aliasToRoutineID[id].flatMap { byID[$0] }
    }

    private static let aliasToRoutineID = [
        "bench-press": "bench", "incline-press": "incline", "shoulder-press": "shoulder", "cable-fly": "fly",
        "triceps-pushdown": "pushdown", "dumbbell-curl": "curl", "hammer-curl": "hammer",
        "lat-pulldown": "lat", "seated-row": "row"
    ]
}
