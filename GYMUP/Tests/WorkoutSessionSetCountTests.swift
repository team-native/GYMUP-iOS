import Foundation
import XCTest
@testable import GYMUP

@MainActor
final class WorkoutSessionSetCountTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    func testRemoveSetDropsLastPendingSetButKeepsAtLeastOne() async throws {
        let viewModel = WorkoutSessionViewModel(routineID: "upper-a", startedAt: start)
        XCTAssertEqual(viewModel.plan.exercises[0].sets.count, 4)

        _ = await viewModel.removeSet(from: 0)
        XCTAssertEqual(viewModel.plan.exercises[0].sets.count, 3)

        _ = await viewModel.removeSet(from: 0)
        _ = await viewModel.removeSet(from: 0)
        XCTAssertEqual(viewModel.plan.exercises[0].sets.count, 1)
        XCTAssertFalse(viewModel.canRemoveSet(from: 0))

        _ = await viewModel.removeSet(from: 0)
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

    func testAddSetStopsAtMaximum() async {
        let viewModel = WorkoutSessionViewModel(routineID: "upper-a", startedAt: start)

        for _ in 0..<30 {
            _ = await viewModel.addSet(to: 0)
        }

        XCTAssertEqual(viewModel.plan.exercises[0].sets.count, WorkoutSessionExercise.maximumSetCount)
        XCTAssertFalse(viewModel.canAddSet(to: 0))
        XCTAssertTrue(viewModel.canRemoveSet(from: 0))
    }

    func testServerWorkoutAddsSetBeyondRoutinePlanAfterServerAcceptsIt() async {
        let planner = MockWorkoutSetPlanner()
        let viewModel = makeServerViewModel(planner: planner)

        let didAdd = await viewModel.addSet(to: 0)

        XCTAssertTrue(didAdd)
        XCTAssertEqual(viewModel.plan.exercises[0].sets.count, 5)
        XCTAssertEqual(planner.requests, [UpdateWorkoutPlannedSetsRequest(sets: 5, expectedVersion: 3)])
        XCTAssertEqual(planner.exerciseIDs, [viewModel.plan.exercises[0].id])
        XCTAssertEqual(viewModel.serverWorkoutVersion, 4)

        let didRemove = await viewModel.removeSet(from: 0)
        XCTAssertTrue(didRemove)
        XCTAssertEqual(viewModel.plan.exercises[0].sets.count, 4)
        XCTAssertEqual(planner.requests.last, UpdateWorkoutPlannedSetsRequest(sets: 4, expectedVersion: 4))
    }

    func testServerRejectionKeepsSetCountAndRetryAppliesIt() async {
        let planner = MockWorkoutSetPlanner()
        planner.failure = APIClientError.server(
            statusCode: 409,
            detail: ServerErrorDetail(code: "WORKOUT_VERSION_CONFLICT", message: "다시 불러와 주세요.")
        )
        let viewModel = makeServerViewModel(planner: planner)

        let didRemove = await viewModel.removeSet(from: 0)

        XCTAssertFalse(didRemove)
        XCTAssertEqual(viewModel.plan.exercises[0].sets.count, 4)
        XCTAssertEqual(viewModel.serverWorkoutVersion, 3)
        XCTAssertEqual(viewModel.failedServerAction, .changeSetCount(exerciseIndex: 0, delta: -1))
        XCTAssertEqual(viewModel.serverActionErrorMessage, "다시 불러와 주세요.")

        planner.failure = nil
        let didRetry = await viewModel.retryFailedServerAction()
        XCTAssertTrue(didRetry)
        XCTAssertEqual(viewModel.plan.exercises[0].sets.count, 3)
        XCTAssertNil(viewModel.failedServerAction)
    }

    private func makeServerViewModel(planner: MockWorkoutSetPlanner) -> WorkoutSessionViewModel {
        WorkoutSessionViewModel(
            plan: .sample(for: "upper-a"),
            startedAt: start,
            serverWorkoutID: "workout-1",
            serverWorkoutVersion: 3,
            progressService: planner
        )
    }

    func testSetCountCannotChangeWhileSetIsBeingSubmitted() async {
        let viewModel = WorkoutSessionViewModel(routineID: "upper-a", startedAt: start)
        viewModel.isSubmittingWorkoutAction = true

        _ = await viewModel.addSet(to: 0)
        _ = await viewModel.removeSet(from: 0)

        XCTAssertEqual(viewModel.plan.exercises[0].sets.count, 4)
        XCTAssertFalse(viewModel.canAddSet(to: 0))
        XCTAssertFalse(viewModel.canRemoveSet(from: 0))
    }
}

private final class MockWorkoutSetPlanner: WorkoutSessionProgressing, WorkoutSetPlanning {
    var failure: Error?
    private(set) var requests: [UpdateWorkoutPlannedSetsRequest] = []
    private(set) var exerciseIDs: [String] = []

    func updatePlannedSets(
        workoutId: String,
        exerciseId: String,
        request: UpdateWorkoutPlannedSetsRequest
    ) async throws -> UpdateWorkoutPlannedSetsResponse {
        requests.append(request)
        exerciseIDs.append(exerciseId)
        if let failure { throw failure }
        return UpdateWorkoutPlannedSetsResponse(
            workoutId: workoutId,
            exerciseId: exerciseId,
            plannedSets: request.sets,
            recordedSets: 0,
            version: request.expectedVersion + 1
        )
    }

    func createSet(
        workoutId: String,
        request: CreateWorkoutSetRequest,
        idempotencyKey: String?
    ) async throws -> CreateWorkoutSetResponse { throw APIClientError.invalidResponse }

    func advanceExercise(
        workoutId: String,
        request: AdvanceWorkoutExerciseRequest
    ) async throws -> AdvanceWorkoutExerciseResponse { throw APIClientError.invalidResponse }

    func startRest(workoutId: String, request: StartRestRequest) async throws -> StartRestResponse {
        throw APIClientError.invalidResponse
    }

    func currentRest(workoutId: String) async throws -> CurrentRestResponse { throw APIClientError.invalidResponse }

    func skipCurrentRest(workoutId: String) async throws -> SkipCurrentRestResponse {
        throw APIClientError.invalidResponse
    }

    func extendCurrentRest(workoutId: String, by seconds: Int) async throws -> ExtendCurrentRestResponse {
        throw APIClientError.invalidResponse
    }
}
