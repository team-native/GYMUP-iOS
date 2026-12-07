import UIKit
import XCTest
@testable import GYMUP

final class RoutineAddExerciseViewModelTests: XCTestCase {
    @MainActor
    func testEmptyRoutineStartsWithFigmaSelectionsAndAddsOnlyNewExercises() {
        let viewModel = RoutineAddExerciseViewModel(existingExercises: [])
        XCTAssertEqual(viewModel.selectedCount, 2)
        XCTAssertEqual(viewModel.exercisesToAdd().map(\.id), ["incline", "fly"])
        viewModel.toggle(RoutineExerciseOption.all[1])
        XCTAssertEqual(viewModel.selectedCount, 1)
    }

    @MainActor
    func testExistingExercisesCannotBeAddedTwiceAndFiltersSearchByName() {
        let viewModel = RoutineAddExerciseViewModel(existingExercises: RoutineExercise.upper)
        XCTAssertEqual(viewModel.selectedCount, 0)
        XCTAssertTrue(viewModel.isSelected(RoutineExerciseOption.all[0]))
        viewModel.toggle(RoutineExerciseOption.all[0])
        XCTAssertEqual(viewModel.selectedCount, 0)

        viewModel.searchText = "딥스"
        XCTAssertEqual(viewModel.visibleOptions.map(\.id), ["dips"])
        viewModel.toggle(viewModel.visibleOptions[0])
        XCTAssertEqual(viewModel.exercisesToAdd().map(\.id), ["dips"])
    }

    /// 운동 종류마다 ID가 겹치지 않고, 모든 부위 탭에 운동과 자세 정보가 들어 있어야 한다.
    func testCatalogCoversEveryCategoryWithGuidance() {
        let ids = ExerciseCatalog.entries.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
        XCTAssertGreaterThanOrEqual(ids.count, 80)
        for category in ExerciseCatalog.categories.dropFirst() {
            XCTAssertFalse(ExerciseCatalog.entries.filter { $0.category == category }.isEmpty, category)
        }
        for entry in ExerciseCatalog.entries {
            XCTAssertEqual(entry.steps.count, 3, entry.id)
            XCTAssertFalse(entry.tip.isEmpty, entry.id)
            XCTAssertLessThanOrEqual(entry.repetitions, 100, entry.id)
            XCTAssertNotNil(UIImage(named: entry.imageAssetName), "\(entry.id) 사진이 없어요")
        }
    }

    @MainActor
    func testArmCategoryShowsArmExercisesAndAddsCatalogValues() throws {
        let viewModel = RoutineAddExerciseViewModel(existingExercises: RoutineExercise.upper)
        viewModel.selectedCategory = "팔"
        XCTAssertTrue(viewModel.visibleOptions.allSatisfy { $0.muscleGroup == "팔" })
        let skull = try XCTUnwrap(viewModel.visibleOptions.first { $0.id == "skull-crusher" })
        viewModel.toggle(skull)
        let added = try XCTUnwrap(viewModel.exercisesToAdd().first)
        XCTAssertEqual(added.name, "라잉 트라이셉스 익스텐션")
        XCTAssertEqual(added.repetitions, 10)
    }

    @MainActor
    func testNewCatalogExerciseUsesCatalogGuideInWorkout() throws {
        let entry = try XCTUnwrap(ExerciseCatalog.entry(for: "hip-thrust"))
        let routine = RoutinePlan(id: "r", name: "R", title: "R", exerciseCount: 1,
                                  durationMinutes: 30, lastPerformed: "", coverAssetName: "",
                                  isRecommended: false, exercises: [entry.makeRoutineExercise()])
        let plan = try XCTUnwrap(WorkoutSessionPlan.make(from: routine))
        XCTAssertEqual(plan.exercises[0].formSteps, entry.steps)
        XCTAssertEqual(plan.exercises[0].guideMuscleGroups, ["둔근", "햄스트링"])
        XCTAssertEqual(plan.exercises[0].displayTitle, "HIP THRUST")
    }
}
