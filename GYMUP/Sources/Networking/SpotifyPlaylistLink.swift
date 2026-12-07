import Foundation
import UIKit

/// Spotify 계정 연결 없이 쓰는 플레이리스트 링크.
/// Spotify Web API는 개발 모드에서 등록한 계정만 쓸 수 있어서, 일반 사용자는 공유 링크로 연결하고 Spotify 앱에서 연다.
enum SpotifyPlaylistLink {
    /// `https://open.spotify.com/playlist/{id}`, `…/intl-ko/playlist/{id}?si=…`, `spotify:playlist:{id}`에서 ID를 꺼낸다.
    static func playlistID(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let candidate: Substring?
        if trimmed.lowercased().hasPrefix("spotify:playlist:") {
            candidate = trimmed.split(separator: ":").last
        } else if let url = URL(string: trimmed), let host = url.host?.lowercased(),
                  host == "open.spotify.com" || host == "play.spotify.com" {
            let parts = url.pathComponents
            candidate = parts.firstIndex(of: "playlist").flatMap { index in
                parts.indices.contains(index + 1) ? Substring(parts[index + 1]) : nil
            }
        } else {
            candidate = nil
        }
        guard let id = candidate.map(String.init),
              (10...40).contains(id.count),
              id.unicodeScalars.allSatisfy({ CharacterSet.alphanumerics.contains($0) && $0.isASCII }) else {
            return nil
        }
        return id
    }

    static func webURL(playlistID: String) -> URL? {
        URL(string: "https://open.spotify.com/playlist/\(playlistID)")
    }

    static func appURL(playlistID: String) -> URL? {
        URL(string: "spotify:playlist:\(playlistID)")
    }

    /// Spotify 앱이 있으면 앱으로, 없으면 웹(설치 안내)으로 연다.
    @MainActor
    static func open(playlistID: String) async {
        if let appURL = appURL(playlistID: playlistID), await UIApplication.shared.open(appURL) { return }
        if let webURL = webURL(playlistID: playlistID) {
            await UIApplication.shared.open(webURL)
        }
    }
}

/// 링크를 루틴에 연결할 항목으로 바꾼다. 이름은 로그인 없이 쓰는 공개 oEmbed에서 가져온다.
struct SpotifyPlaylistLinkResolver {
    static let fallbackName = "Spotify 플레이리스트"
    var session: URLSession = .shared

    func resolve(_ text: String) async throws -> PlaylistCatalogItem {
        guard let id = SpotifyPlaylistLink.playlistID(from: text),
              let webURL = SpotifyPlaylistLink.webURL(playlistID: id) else {
            throw PlaylistProviderError.playlistLoadFailed(
                "Spotify 플레이리스트 링크가 아니에요. Spotify 앱에서 공유 → 링크 복사로 받은 주소를 붙여 넣어 주세요."
            )
        }
        let name = await fetchTitle(for: webURL) ?? Self.fallbackName
        return PlaylistCatalogItem(provider: .spotify, playlistId: id, name: name, externalUrl: webURL.absoluteString)
    }

    private func fetchTitle(for url: URL) async -> String? {
        var components = URLComponents(string: "https://open.spotify.com/oembed")
        components?.queryItems = [URLQueryItem(name: "url", value: url.absoluteString)]
        guard let oembedURL = components?.url,
              let (data, response) = try? await session.data(from: oembedURL),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let body = try? JSONDecoder().decode(SpotifyOEmbedResponse.self, from: data) else {
            return nil
        }
        let title = body.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? nil : title
    }
}

struct SpotifyOEmbedResponse: Decodable {
    let title: String
}
