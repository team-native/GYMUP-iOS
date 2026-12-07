import XCTest
@testable import GYMUP

final class SpotifyPlaylistLinkTests: XCTestCase {
    private let id = "37i9dQZF1DX76Wlfdnj7AP"

    func testParsesShareLinksAndAppURI() {
        XCTAssertEqual(SpotifyPlaylistLink.playlistID(from: "https://open.spotify.com/playlist/\(id)?si=abc123"), id)
        XCTAssertEqual(SpotifyPlaylistLink.playlistID(from: "  https://open.spotify.com/intl-ko/playlist/\(id)\n"), id)
        XCTAssertEqual(SpotifyPlaylistLink.playlistID(from: "spotify:playlist:\(id)"), id)
    }

    func testRejectsNonPlaylistLinks() {
        XCTAssertNil(SpotifyPlaylistLink.playlistID(from: "https://open.spotify.com/track/\(id)"))
        XCTAssertNil(SpotifyPlaylistLink.playlistID(from: "https://example.com/playlist/\(id)"))
        XCTAssertNil(SpotifyPlaylistLink.playlistID(from: "https://open.spotify.com/playlist/../../x"))
        XCTAssertNil(SpotifyPlaylistLink.playlistID(from: "힙합 플레이리스트"))
    }

    /// 이름을 못 가져와도(네트워크 실패) 기본 이름으로 연결할 수 있다.
    func testResolverFallsBackToDefaultNameWhenTitleUnavailable() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FailingURLProtocol.self]
        let resolver = SpotifyPlaylistLinkResolver(session: URLSession(configuration: configuration))

        let item = try await resolver.resolve("https://open.spotify.com/playlist/\(id)?si=x")

        XCTAssertEqual(item.provider, .spotify)
        XCTAssertEqual(item.playlistId, id)
        XCTAssertEqual(item.name, SpotifyPlaylistLinkResolver.fallbackName)
        XCTAssertEqual(item.externalUrl, "https://open.spotify.com/playlist/\(id)")
    }

    func testResolverRejectsInvalidLink() async {
        do {
            _ = try await SpotifyPlaylistLinkResolver().resolve("https://open.spotify.com/album/\(id)")
            XCTFail("앨범 링크는 받지 않아야 해요")
        } catch {
            XCTAssertNotNil((error as? LocalizedError)?.errorDescription)
        }
    }
}

private final class FailingURLProtocol: URLProtocol {
    override static func canInit(with request: URLRequest) -> Bool { true }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() { client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet)) }
    override func stopLoading() {}
}
