import XCTest
@testable import GYMUP

final class WorkoutSessionGuidanceAPITests: XCTestCase {
    @MainActor
    func testFirstTimeStatusShowsPromptForFirstTimeExercise() async throws {
        let service = MockExerciseGuidanceService()
        service.firstTimeStatusResponse = firstTimeStatus(exerciseID: "bench-press", isFirstTime: true)
        let viewModel = makeViewModel(service: service)
        let exercise = try XCTUnwrap(viewModel.plan.exercises.first)

        XCTAssertTrue(exercise.hasPreviousPerformance)
        await viewModel.exerciseGuidance.loadFirstTimeStatus(for: exercise.id, in: viewModel.plan)

        XCTAssertEqual(service.firstTimeStatusRequests, [exercise.id])
        XCTAssertTrue(viewModel.exerciseGuidance.shouldShowFirstExercisePrompt(for: exercise))
    }

    @MainActor
    func testNonFirstTimeStatusHidesPromptDespiteMissingLocalRecord() async throws {
        let service = MockExerciseGuidanceService()
        service.firstTimeStatusResponse = firstTimeStatus(exerciseID: "incline-press", isFirstTime: false)
        let viewModel = makeViewModel(service: service)
        let exercise = try XCTUnwrap(viewModel.plan.exercises.dropFirst().first)

        XCTAssertFalse(exercise.hasPreviousPerformance)
        await viewModel.exerciseGuidance.loadFirstTimeStatus(for: exercise.id, in: viewModel.plan)

        XCTAssertFalse(viewModel.exerciseGuidance.shouldShowFirstExercisePrompt(for: exercise))
        XCTAssertNil(viewModel.exerciseGuidance.firstTimeStatusErrors[exercise.id])
    }

    @MainActor
    func testPromptIsHiddenWhenGuideIsUnavailable() async throws {
        let service = MockExerciseGuidanceService()
        service.firstTimeStatusResponse = firstTimeStatus(
            exerciseID: "incline-press",
            isFirstTime: true,
            guideAvailable: false
        )
        let viewModel = makeViewModel(service: service)
        let exercise = try XCTUnwrap(viewModel.plan.exercises.dropFirst().first)

        await viewModel.exerciseGuidance.loadFirstTimeStatus(for: exercise.id, in: viewModel.plan)

        XCTAssertFalse(viewModel.exerciseGuidance.shouldShowFirstExercisePrompt(for: exercise))
    }

    @MainActor
    func testFirstTimeStatusErrorFallsBackToLocalHistory() async throws {
        let service = MockExerciseGuidanceService()
        service.firstTimeStatusError = serverError(message: "상태 조회 실패")
        let viewModel = makeViewModel(service: service)
        let exercise = try XCTUnwrap(viewModel.plan.exercises.dropFirst().first)

        await viewModel.exerciseGuidance.loadFirstTimeStatus(for: exercise.id, in: viewModel.plan)

        XCTAssertNil(viewModel.exerciseGuidance.firstTimeStatuses[exercise.id])
        XCTAssertEqual(viewModel.exerciseGuidance.firstTimeStatusErrors[exercise.id], "상태 조회 실패")
        XCTAssertTrue(viewModel.exerciseGuidance.shouldShowFirstExercisePrompt(for: exercise))
    }

    @MainActor
    func testGuideResponseProvidesServerContent() async throws {
        let service = MockExerciseGuidanceService()
        service.guideResponse = guide(exerciseID: "bench-press")
        let viewModel = makeViewModel(service: service)

        await viewModel.exerciseGuidance.loadExerciseGuide(for: "bench-press", in: viewModel.plan)

        XCTAssertEqual(service.guideRequests, ["bench-press"])
        XCTAssertEqual(viewModel.exerciseGuidance.exerciseGuide(for: "bench-press")?.targetMuscles, ["chest"])
        XCTAssertEqual(viewModel.exerciseGuidance.exerciseGuide(for: "bench-press")?.keyPoints, ["brace"])
        XCTAssertEqual(viewModel.exerciseGuidance.exerciseGuide(for: "bench-press")?.commonMistakes, ["bounce"])
        XCTAssertNil(viewModel.exerciseGuidance.exerciseGuideError(for: "bench-press"))
    }

    @MainActor
    func testGuideErrorKeepsLocalGuideAvailableAndRetryLoadsServerGuide() async throws {
        let service = MockExerciseGuidanceService()
        service.nextGuideError = serverError(message: "가이드 조회 실패")
        let viewModel = makeViewModel(service: service)

        await viewModel.exerciseGuidance.loadExerciseGuide(for: "bench-press", in: viewModel.plan)

        XCTAssertNil(viewModel.exerciseGuidance.exerciseGuide(for: "bench-press"))
        XCTAssertEqual(viewModel.exerciseGuidance.exerciseGuideError(for: "bench-press"), "가이드 조회 실패")
        XCTAssertFalse(try XCTUnwrap(viewModel.plan.exercises.first).formSteps.isEmpty)

        service.guideResponse = guide(exerciseID: "bench-press")
        await viewModel.exerciseGuidance.loadExerciseGuide(for: "bench-press", in: viewModel.plan)

        XCTAssertEqual(viewModel.exerciseGuidance.exerciseGuide(for: "bench-press")?.keyPoints, ["brace"])
        XCTAssertNil(viewModel.exerciseGuidance.exerciseGuideError(for: "bench-press"))
        XCTAssertEqual(service.guideRequests, ["bench-press", "bench-press"])
    }

    @MainActor
    func testGuideResponseWithDifferentExerciseIDIsRejected() async {
        let service = MockExerciseGuidanceService()
        service.guideResponse = guide(exerciseID: "incline-press")
        let viewModel = makeViewModel(service: service)

        await viewModel.exerciseGuidance.loadExerciseGuide(for: "bench-press", in: viewModel.plan)

        XCTAssertNil(viewModel.exerciseGuidance.exerciseGuide(for: "bench-press"))
        XCTAssertEqual(viewModel.exerciseGuidance.exerciseGuideError(for: "bench-press"), "자세 가이드를 불러오지 못했어요.")
    }

    @MainActor
    func testMissingServerGuideIsNotShownAsError() async throws {
        let service = MockExerciseGuidanceService()
        service.nextGuideError = APIClientError.server(
            statusCode: 404,
            detail: ServerErrorDetail(code: "GUIDE_NOT_FOUND", message: "No guide is configured for this exercise")
        )
        let viewModel = makeViewModel(service: service)

        await viewModel.exerciseGuidance.loadExerciseGuide(for: "bench-press", in: viewModel.plan)

        XCTAssertNil(viewModel.exerciseGuidance.exerciseGuide(for: "bench-press"))
        XCTAssertNil(viewModel.exerciseGuidance.exerciseGuideError(for: "bench-press"))
        XCTAssertFalse(try XCTUnwrap(viewModel.plan.exercises.first).formSteps.isEmpty)
    }

    @MainActor
    private func makeViewModel(service: MockExerciseGuidanceService) -> WorkoutSessionViewModel {
        WorkoutSessionViewModel(
            routineID: "upper-a",
            goalSettings: nil,
            exerciseGuidanceService: service
        )
    }

    private func firstTimeStatus(
        exerciseID: String,
        isFirstTime: Bool,
        guideAvailable: Bool = true
    ) -> ExerciseFirstTimeStatusResponse {
        ExerciseFirstTimeStatusResponse(
            exerciseId: exerciseID,
            isFirstTime: isFirstTime,
            guideAvailable: guideAvailable
        )
    }

    private func guide(exerciseID: String) -> ExerciseGuideResponse {
        ExerciseGuideResponse(
            exerciseId: exerciseID,
            mediaUrl: "https://cdn.example.test/guide.mp4",
            targetMuscles: ["chest"],
            keyPoints: ["brace"],
            commonMistakes: ["bounce"]
        )
    }

    private func serverError(message: String) -> APIClientError {
        .server(statusCode: 503, detail: ServerErrorDetail(code: "TEMPORARY_FAILURE", message: message))
    }
}

@MainActor
private final class MockExerciseGuidanceService: ExerciseGuidanceReading {
    var firstTimeStatusResponse: ExerciseFirstTimeStatusResponse?
    var guideResponse: ExerciseGuideResponse?
    var firstTimeStatusError: Error?
    var nextGuideError: Error?
    private(set) var firstTimeStatusRequests: [String] = []
    private(set) var guideRequests: [String] = []

    func firstTimeStatus(exerciseId: String) async throws -> ExerciseFirstTimeStatusResponse {
        firstTimeStatusRequests.append(exerciseId)
        if let firstTimeStatusError { throw firstTimeStatusError }
        guard let firstTimeStatusResponse else { throw APIClientError.invalidResponse }
        return firstTimeStatusResponse
    }

    func guide(exerciseId: String) async throws -> ExerciseGuideResponse {
        guideRequests.append(exerciseId)
        if let nextGuideError {
            self.nextGuideError = nil
            throw nextGuideError
        }
        guard let guideResponse else { throw APIClientError.invalidResponse }
        return guideResponse
    }
}
