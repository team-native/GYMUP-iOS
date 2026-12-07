import Foundation
import MusicKit

/// 루틴에 연결된 플레이리스트 안의 곡 하나. 곡 목록 시트에서 보여 주기만 하고 저장하지 않는다.
struct PlaylistTrackPreview: Identifiable, Equatable {
    let id: String
    let title: String
    let artist: String
    let durationSeconds: Int?
    let artworkURL: URL?

    /// "3:25" 같은 곡 길이. 길이를 모르면 nil.
    var durationText: String? {
        guard let durationSeconds, durationSeconds > 0 else { return nil }
        return String(format: "%d:%02d", durationSeconds / 60, durationSeconds % 60)
    }
}

/// 연결된 플레이리스트의 곡을 음악 서비스에서 불러온다.
enum PlaylistTrackLoader {
    /// 시트가 너무 길어지지 않도록 앞에서부터 이만큼만 불러온다.
    static let maximumTrackCount = 200

    static func tracks(for reference: RoutinePlaylistReference) async throws -> [PlaylistTrackPreview] {
        switch reference.provider {
        case .spotify:
            try await SpotifyPlaylistProvider().fetchTracks(playlistId: reference.playlistId)
        case .appleMusic:
            try await AppleMusicPlaylistProvider().fetchTracks(playlistId: reference.playlistId)
        }
    }
}

extension AppleMusicPlaylistProvider {
    func fetchTracks(playlistId: String) async throws -> [PlaylistTrackPreview] {
        let authorization = await MusicAuthorization.request()
        guard authorization == .authorized else {
            throw PlaylistProviderError.authorizationDenied("Apple Music 라이브러리 접근이 허용되지 않았어요.")
        }
        var request = MusicLibraryRequest<MusicKit.Playlist>()
        request.filter(matching: \.id, equalTo: MusicItemID(playlistId))
        guard let playlist = try await request.response().items.first else {
            throw PlaylistProviderError.playlistLoadFailed("Apple Music 보관함에서 이 플레이리스트를 찾지 못했어요.")
        }
        let detailed = try await playlist.with([.tracks])
        return (detailed.tracks ?? []).prefix(PlaylistTrackLoader.maximumTrackCount).map { track in
            PlaylistTrackPreview(
                id: track.id.rawValue,
                title: track.title,
                artist: track.artistName,
                durationSeconds: track.duration.map { Int($0.rounded()) },
                artworkURL: track.artwork?.url(width: 120, height: 120)
            )
        }
    }
}

extension SpotifyPlaylistProvider {
    func fetchTracks(playlistId: String) async throws -> [PlaylistTrackPreview] {
        guard let configuration else {
            throw PlaylistProviderError.notConfigured("Spotify Client ID 설정이 필요해요.")
        }
        guard let encodedID = playlistId.addingPercentEncoding(withAllowedCharacters: .alphanumerics),
              var nextURL = URL(string: "https://api.spotify.com/v1/playlists/\(encodedID)/items?limit=50"),
              let legacyURL = URL(string: "https://api.spotify.com/v1/playlists/\(encodedID)/tracks?limit=50") else {
            throw PlaylistProviderError.playlistLoadFailed("Spotify 플레이리스트 주소를 만들지 못했어요.")
        }
        var credentials = try await validCredentials(configuration: configuration)
        var didRefreshAfterUnauthorized = false
        var results: [PlaylistTrackPreview] = []

        while results.count < PlaylistTrackLoader.maximumTrackCount {
            var request = URLRequest(url: nextURL)
            request.setValue("Bearer \(credentials.accessToken)", forHTTPHeaderField: "Authorization")
            let (data, response) = try await session.data(for: request)
            guard let statusCode = (response as? HTTPURLResponse)?.statusCode else {
                throw PlaylistProviderError.playlistLoadFailed("Spotify 응답을 확인하지 못했어요.")
            }
            if statusCode == 401 {
                guard !didRefreshAfterUnauthorized else {
                    throw PlaylistProviderError.notConnected("Spotify 연결이 만료됐어요. 다시 연결해 주세요.")
                }
                didRefreshAfterUnauthorized = true
                credentials = try await refreshCredentials(credentials, configuration: configuration)
                continue
            }
            if statusCode == 404, results.isEmpty, nextURL != legacyURL {
                // 새 주소를 아직 받지 않는 환경이면 예전 곡 목록 주소로 한 번 더 시도한다.
                nextURL = legacyURL
                continue
            }
            try Self.checkTrackListStatus(statusCode)

            let page = try JSONDecoder().decode(SpotifyPlaylistItemsPage.self, from: data)
            results.append(contentsOf: page.items.compactMap(\.preview))
            guard let next = page.next, let url = URL(string: next), url.host == "api.spotify.com" else { break }
            nextURL = url
        }
        return Array(results.prefix(PlaylistTrackLoader.maximumTrackCount))
    }

    private static func checkTrackListStatus(_ statusCode: Int) throws {
        switch statusCode {
        case 200..<300:
            return
        case 403, 404:
            // Spotify는 본인이 만들었거나 함께 편집하는 플레이리스트만 곡 목록을 보여 준다.
            throw PlaylistProviderError.playlistLoadFailed(
                "이 플레이리스트는 곡 목록을 볼 수 없어요. 내가 만든 Spotify 플레이리스트만 곡을 보여 줄 수 있어요."
            )
        default:
            throw PlaylistProviderError.playlistLoadFailed(message(for: statusCode))
        }
    }
}

/// `GET /v1/playlists/{id}/items` 응답. 곡은 `item`에 오고, 예전 형식은 `track`에 온다.
struct SpotifyPlaylistItemsPage: Decodable {
    let next: String?
    let items: [SpotifyPlaylistItem]
}

struct SpotifyPlaylistItem: Decodable {
    let item: SpotifyPlaylistTrack?
    let track: SpotifyPlaylistTrack?

    /// 지워졌거나 재생할 수 없는 곡(값이 비어 있음)은 목록에서 뺀다.
    var preview: PlaylistTrackPreview? {
        guard let track = item ?? track, !track.name.isEmpty else { return nil }
        let images = track.album?.images ?? []
        let artwork = images.sorted { ($0.width ?? 0) < ($1.width ?? 0) }.first { ($0.width ?? 0) >= 100 }
            ?? images.first
        return PlaylistTrackPreview(
            id: track.id ?? track.uri ?? UUID().uuidString,
            title: track.name,
            artist: (track.artists ?? []).map(\.name).joined(separator: ", "),
            durationSeconds: track.durationMs.map { $0 / 1000 },
            artworkURL: artwork.flatMap { URL(string: $0.url) }
        )
    }
}

struct SpotifyPlaylistTrack: Decodable {
    let id: String?
    let uri: String?
    let name: String
    let durationMs: Int?
    let artists: [SpotifyArtist]?
    let album: SpotifyAlbum?

    enum CodingKeys: String, CodingKey {
        case id, uri, name, artists, album
        case durationMs = "duration_ms"
    }

    struct SpotifyArtist: Decodable {
        let name: String
    }

    struct SpotifyAlbum: Decodable {
        let images: [SpotifyImage]
    }

    struct SpotifyImage: Decodable {
        let url: String
        let width: Int?
    }
}
