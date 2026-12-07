import XCTest
@testable import GYMUP

final class PlaylistTracksTests: XCTestCase {
    private let reference = RoutinePlaylistReference(
        provider: .spotify, playlistId: "abc", playlistName: "힙합", externalUrl: "https://open.spotify.com/playlist/abc"
    )

    /// Spotify 곡 목록은 새 형식(`item`)과 예전 형식(`track`)을 모두 읽고, 비어 있는 곡은 뺀다.
    func testSpotifyItemsDecodeBothFormatsAndSkipRemovedTracks() throws {
        let json = Data("""
        {"next":null,"items":[
          {"item":{"id":"t1","name":"Heavy Set","duration_ms":205000,"artists":[{"name":"A"},{"name":"B"}],
                   "album":{"images":[{"url":"https://i.test/640.jpg","width":640},{"url":"https://i.test/300.jpg","width":300}]}}},
          {"track":{"id":"t2","name":"Last Rep","duration_ms":178000,"artists":[{"name":"C"}],"album":{"images":[]}}},
          {"item":null,"track":null}
        ]}
        """.utf8)
        let page = try JSONDecoder().decode(SpotifyPlaylistItemsPage.self, from: json)
        let tracks = page.items.compactMap(\.preview)

        XCTAssertEqual(tracks.map(\.title), ["Heavy Set", "Last Rep"])
        XCTAssertEqual(tracks[0].artist, "A, B")
        XCTAssertEqual(tracks[0].durationText, "3:25")
        XCTAssertEqual(tracks[0].artworkURL?.absoluteString, "https://i.test/300.jpg")
        XCTAssertNil(tracks[1].artworkURL)
    }

    func testDurationTextIsHiddenWhenUnknown() {
        let track = PlaylistTrackPreview(id: "1", title: "곡", artist: "", durationSeconds: nil, artworkURL: nil)
        XCTAssertNil(track.durationText)
        XCTAssertEqual(
            PlaylistTrackPreview(id: "2", title: "곡", artist: "", durationSeconds: 65, artworkURL: nil).durationText,
            "1:05"
        )
    }

    /// 곡을 불러오면 곡 수와 전체 길이를 요약하고, 한 시간을 넘으면 시간으로 보여 준다.
    @MainActor
    func testViewModelSummarizesLoadedTracks() async {
        let tracks = (1...18).map {
            PlaylistTrackPreview(id: "\($0)", title: "곡 \($0)", artist: "가수", durationSeconds: 214, artworkURL: nil)
        }
        let viewModel = PlaylistTracksViewModel(reference: reference) { _ in tracks }
        await viewModel.load()

        XCTAssertEqual(viewModel.state, .loaded(tracks))
        XCTAssertEqual(viewModel.summaryText, "18곡 · 1시간 4분")
    }

    /// 불러오기에 실패하면 음악 서비스가 준 안내 문구를 그대로 보여 준다.
    @MainActor
    func testViewModelShowsProviderMessageOnFailure() async {
        let viewModel = PlaylistTracksViewModel(reference: reference) { _ in
            throw PlaylistProviderError.notConnected("Spotify 계정을 연결해 주세요.")
        }
        await viewModel.load()

        XCTAssertEqual(viewModel.state, .failed("Spotify 계정을 연결해 주세요."))
        XCTAssertNil(viewModel.summaryText)
    }
}
