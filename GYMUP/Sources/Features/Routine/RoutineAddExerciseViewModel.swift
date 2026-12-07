import Foundation
import Observation

struct RoutineExerciseOption: Identifiable, Hashable {
    let exercise: RoutineExercise
    let equipment: String
    let muscleGroup: String
    let difficulty: String?

    var id: String { exercise.id }
    var descriptor: String {
        [equipment, muscleGroup, difficulty].compactMap { $0 }.joined(separator: " · ")
    }

    /// 운동 카탈로그 전체. 기본 루틴에 있던 운동은 원래 세트·중량 값을 그대로 쓴다.
    static let all: [RoutineExerciseOption] = {
        let presets = Dictionary(
            (RoutineExercise.upper + RoutineExercise.lower + RoutineExercise.back).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        return ExerciseCatalog.entries.map { entry in
            RoutineExerciseOption(exercise: presets[entry.id] ?? entry.makeRoutineExercise(),
                                  equipment: entry.equipment, muscleGroup: entry.category, difficulty: entry.focusMuscle)
        }
    }()
}

@Observable
@MainActor
final class RoutineAddExerciseViewModel {
    let existingExerciseIDs: Set<String>
    var selectedExerciseIDs: Set<String>
    var searchText = ""
    var selectedCategory = "가슴"

    init(existingExercises: [RoutineExercise]) {
        existingExerciseIDs = Set(existingExercises.map(\.id))
        selectedExerciseIDs = existingExercises.isEmpty ? ["incline", "fly"] : []
    }

    var selectedCount: Int { selectedExerciseIDs.subtracting(existingExerciseIDs).count }

    var visibleOptions: [RoutineExerciseOption] {
        RoutineExerciseOption.all.filter { option in
            let matchesCategory = selectedCategory == "전체" || option.muscleGroup == selectedCategory
            let search = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesSearch = search.isEmpty ||
                option.exercise.name.localizedCaseInsensitiveContains(search) ||
                option.descriptor.localizedCaseInsensitiveContains(search)
            return matchesCategory && matchesSearch
        }
    }

    func isSelected(_ option: RoutineExerciseOption) -> Bool {
        existingExerciseIDs.contains(option.id) || selectedExerciseIDs.contains(option.id)
    }

    func toggle(_ option: RoutineExerciseOption) {
        guard !existingExerciseIDs.contains(option.id) else { return }
        if selectedExerciseIDs.contains(option.id) {
            selectedExerciseIDs.remove(option.id)
        } else {
            selectedExerciseIDs.insert(option.id)
        }
    }

    func exercisesToAdd() -> [RoutineExercise] {
        RoutineExerciseOption.all
            .filter { selectedExerciseIDs.contains($0.id) && !existingExerciseIDs.contains($0.id) }
            .map { option in
                var exercise = option.exercise
                exercise.restSeconds = WorkoutSettings.shared.restSeconds
                return exercise
            }
    }
}
