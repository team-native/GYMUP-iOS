import XCTest
@testable import GYMUP

@MainActor
final class SpotifyPlaybackStateTests: XCTestCase {
    private let playlist = "spotify:playlist:abc"

    func testStartsPausedWithNothingPlaying() {
        let state = SpotifyPlaybackState()
        XCTAssertFalse(state.isPlaying)
        XCTAssertEqual(state.command(for: playlist), .play)
    }

    func testPausedSamePlaylistResumes() {
        let state = SpotifyPlaybackState()
        state.update(isPaused: true, contextURI: playlist)
        XCTAssertEqual(state.command(for: playlist), .resume)
    }

    func testPausedOtherPlaylistStartsOver() {
        let state = SpotifyPlaybackState()
        state.update(isPaused: true, contextURI: "spotify:playlist:other")
        XCTAssertEqual(state.command(for: playlist), .play)
    }

    func testPlayingStateFollowsSpotify() {
        let state = SpotifyPlaybackState()
        state.update(isPaused: false, contextURI: playlist)
        XCTAssertTrue(state.isPlaying)

        // Spotify 앱이나 잠금화면에서 멈춘 경우
        state.update(isPaused: true, contextURI: playlist)
        XCTAssertFalse(state.isPlaying)
    }
}
