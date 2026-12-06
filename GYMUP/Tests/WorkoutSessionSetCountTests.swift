import Foundation
import XCTest
@testable import GYMUP

@MainActor
final class WorkoutSessionSetCountTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    func testRemoveSetDropsLastPendingSetButKeepsAtLeastOne() throws {
        let viewModel = WorkoutSessionViewModel(routineID: "upper-a", startedAt: start)
        XCTAssertEqual(viewModel.plan.exercises[0].sets.count, 4)

        viewModel.removeSet(from: 0)
        XCTAssertEqual(viewModel.plan.exercises[0].sets.count, 3)

        viewModel.removeSet(from: 0)
        viewModel.removeSet(from: 0)
        XCTAssertEqual(viewModel.plan.exercises[0].sets.count, 1)
        XCTAssertFalse(viewModel.canRemoveSet(from: 0))

        viewModel.removeSet(from: 0)
        XCTAssertEqual(viewModel.plan.exercises[0].sets.count, 1)
    }

    func testCompletedLastSetCannotBeRemoved() throws {
        var exercise = try XCTUnwrap(WorkoutSessionViewModel(routineID: "upper-a", startedAt: start).plan.exercises.first)
        for index in exercise.sets.indices {
            exercise.sets[index].isCompleted = true
        }

        XCTAssertFalse(exercise.canRemoveSet)
        XCTAssertFalse(exercise.removeLastPendingSet())
        XCTAssertEqual(exercise.sets.count, 4)
    }

    func testAddSetStopsAtMaximum() {
        let viewModel = WorkoutSessionViewModel(routineID: "upper-a", startedAt: start)

        for _ in 0..<30 {
            viewModel.addSet(to: 0)
        }

        XCTAssertEqual(viewModel.plan.exercises[0].sets.count, WorkoutSessionExercise.maximumSetCount)
        XCTAssertFalse(viewModel.canAddSet(to: 0))
        XCTAssertTrue(viewModel.canRemoveSet(from: 0))
    }

    func testServerWorkoutCanOnlyRestoreRemovedSetsUpToPlannedCount() {
        let viewModel = WorkoutSessionViewModel(
            plan: .sample(for: "upper-a"),
            startedAt: start,
            serverWorkoutID: "workout-1"
        )
        XCTAssertFalse(viewModel.canAddSet(to: 0))
        viewModel.addSet(to: 0)
        XCTAssertEqual(viewModel.plan.exercises[0].sets.count, 4)

        viewModel.removeSet(from: 0)
        XCTAssertEqual(viewModel.plan.exercises[0].sets.count, 3)
        XCTAssertTrue(viewModel.canAddSet(to: 0))

        viewModel.addSet(to: 0)
        viewModel.addSet(to: 0)
        XCTAssertEqual(viewModel.plan.exercises[0].sets.count, 4)
    }

    func testSetCountCannotChangeWhileSetIsBeingSubmitted() {
        let viewModel = WorkoutSessionViewModel(routineID: "upper-a", startedAt: start)
        viewModel.isSubmittingWorkoutAction = true

        viewModel.addSet(to: 0)
        viewModel.removeSet(from: 0)

        XCTAssertEqual(viewModel.plan.exercises[0].sets.count, 4)
        XCTAssertFalse(viewModel.canAddSet(to: 0))
        XCTAssertFalse(viewModel.canRemoveSet(from: 0))
    }
}
