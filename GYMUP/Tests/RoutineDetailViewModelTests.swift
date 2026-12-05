import XCTest
@testable import GYMUP

final class RoutineDetailViewModelTests: XCTestCase {
    @MainActor
    func testDetailReadsCurrentSharedStore() {
        let store = RoutineStore()
        let viewModel = RoutineDetailViewModel(store: store, routineID: "upper-a")
        XCTAssertNotNil(viewModel.routine)
        store.routines.removeAll { $0.id == "upper-a" }
        XCTAssertNil(viewModel.routine)
        XCTAssertTrue(viewModel.summary.isEmpty)
    }

    func testExerciseSummaryReflectsEditedRestAndWeight() {
        var exercise = RoutineExercise.upper[0]
        exercise.restSeconds = 75
        exercise.weight = 22.5
        XCTAssertEqual(exercise.restTitle, "1:15")
        XCTAssertEqual(exercise.weightTitle, "22.5")
        exercise.restSeconds = 0
        XCTAssertEqual(exercise.restTitle, "0:00")
    }

    @MainActor
    func testStoringPlaylistKeepsOnlyOneLinkPerRoutine() throws {
        let store = RoutineStore()
        store.storePlaylistReference(Self.reference(.appleMusic, "a-1"), for: "upper-a")
        store.storePlaylistReference(Self.reference(.spotify, "s-1"), for: "upper-a")

        let routine = try XCTUnwrap(store.routine(id: "upper-a"))
        XCTAssertEqual(routine.linkedPlaylist?.playlistId, "s-1")
        XCTAssertNil(store.playlistReference(for: "upper-a", provider: .appleMusic))

        store.storePlaylistReference(nil, for: "upper-a")
        XCTAssertNil(store.routine(id: "upper-a")?.linkedPlaylist)
    }

    @MainActor
    func testRefreshPlaylistAppliesServerLinkAndClearsWhenServerHasNone() async {
        let store = RoutineStore()
        store.storeServerRoutineID("server-1", for: "upper-a")
        store.storePlaylistReference(Self.reference(.appleMusic, "old"), for: "upper-a")
        let reader = StubPlaylistReader(result: .success(Self.lookup(provider: "spotify", playlistID: "s-9")))
        let viewModel = RoutineDetailViewModel(store: store, routineID: "upper-a", playlistReader: reader)

        await viewModel.refreshPlaylist()
        XCTAssertEqual(viewModel.routine?.linkedPlaylist?.provider, .spotify)
        XCTAssertEqual(viewModel.routine?.linkedPlaylist?.playlistId, "s-9")

        reader.result = .success(RoutinePlaylistLookupResponse(routineId: "server-1", playlist: nil, updatedAt: "t"))
        await viewModel.refreshPlaylist()
        XCTAssertNil(viewModel.routine?.linkedPlaylist)
        XCTAssertEqual(reader.requestedRoutineIDs, ["server-1", "server-1"])
    }

    @MainActor
    func testRefreshPlaylistKeepsLocalLinkOnFailureOrWithoutServerRoutine() async {
        let store = RoutineStore()
        store.storePlaylistReference(Self.reference(.appleMusic, "local"), for: "upper-a")
        let reader = StubPlaylistReader(result: .failure(URLError(.notConnectedToInternet)))

        await store.refreshPlaylist(for: "upper-a", using: reader)
        XCTAssertTrue(reader.requestedRoutineIDs.isEmpty, "서버 루틴 ID가 없으면 요청하지 않는다")

        store.storeServerRoutineID("server-1", for: "upper-a")
        await store.refreshPlaylist(for: "upper-a", using: reader)
        reader.result = .success(Self.lookup(provider: "youtube", playlistID: "x"))
        await store.refreshPlaylist(for: "upper-a", using: reader)

        XCTAssertEqual(store.routine(id: "upper-a")?.linkedPlaylist?.playlistId, "local")
    }

    @MainActor
    func testWorkoutPlanAndMusicSheetPreselectLinkedPlaylist() throws {
        let store = RoutineStore()
        store.storePlaylistReference(Self.reference(.spotify, "s-1"), for: "upper-a")
        let plan = try XCTUnwrap(WorkoutSessionPlan.make(from: XCTUnwrap(store.routine(id: "upper-a"))))
        XCTAssertEqual(plan.linkedPlaylist?.playlistId, "s-1")

        let music = WorkoutMusicPlaybackViewModel(linkedPlaylist: plan.linkedPlaylist)
        XCTAssertEqual(music.selectedProvider, .spotify)
        XCTAssertEqual(music.selectedPlaylistID, "s-1")
    }

    private static func reference(_ provider: PlaylistProvider, _ playlistID: String) -> RoutinePlaylistReference {
        RoutinePlaylistReference(
            provider: provider,
            playlistId: playlistID,
            playlistName: "Playlist \(playlistID)",
            externalUrl: "https://example.com/\(playlistID)"
        )
    }

    private static func lookup(provider: String, playlistID: String) -> RoutinePlaylistLookupResponse {
        RoutinePlaylistLookupResponse(
            routineId: "server-1",
            playlist: RoutinePlaylistResponse(
                provider: provider,
                playlistId: playlistID,
                playlistName: "Server \(playlistID)",
                externalUrl: "https://example.com/\(playlistID)"
            ),
            updatedAt: "2026-12-05T01:00:00Z"
        )
    }
}

private final class StubPlaylistReader: RoutinePlaylistReading {
    var result: Result<RoutinePlaylistLookupResponse, Error>
    private(set) var requestedRoutineIDs: [String] = []

    init(result: Result<RoutinePlaylistLookupResponse, Error>) {
        self.result = result
    }

    func playlist(routineId: String) async throws -> RoutinePlaylistLookupResponse {
        requestedRoutineIDs.append(routineId)
        return try result.get()
    }
}
