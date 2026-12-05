import Foundation
import MusicKit
import Observation
import SpotifyiOS

@Observable
@MainActor
final class WorkoutMusicPlaybackViewModel {
    private let catalog = PlaylistCatalogViewModel()
    private let spotify = SpotifyPlaylistProvider()
    private let appleMusic = AppleMusicPlaybackService()
    private let spotifyRemote = SpotifyRemotePlayer.shared

    private(set) var items: [PlaylistCatalogItem] = []
    private(set) var isLoading = false
    private(set) var isPlaying = false
    private(set) var errorMessage: String?
    private(set) var needsSpotifyConnection = false
    var selectedProvider: PlaylistProvider = .appleMusic
    var selectedPlaylistID: String?
    /// 루틴에 연결된 플레이리스트. 있으면 그 서비스와 항목을 먼저 고른다.
    let linkedPlaylist: RoutinePlaylistReference?

    init(linkedPlaylist: RoutinePlaylistReference? = nil) {
        self.linkedPlaylist = linkedPlaylist
        if let linkedPlaylist {
            selectedProvider = linkedPlaylist.provider
            selectedPlaylistID = linkedPlaylist.playlistId
        }
    }

    func load(provider: PlaylistProvider) async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        needsSpotifyConnection = false
        defer { isLoading = false }

        if provider == .spotify, SpotifyPlaylistConfiguration.from() == nil {
            items = []
            errorMessage = "Spotify Client ID 설정이 필요해요. 앱 설정에서 Client ID를 등록해 주세요."
            return
        }

        await catalog.load(provider: provider)
        items = catalog.items
        errorMessage = catalog.errorMessage
        needsSpotifyConnection = catalog.needsSpotifyConnection
        selectPreferredPlaylist()
    }

    /// 지금 선택이 목록에 없으면 연결된 플레이리스트, 그다음 첫 항목 순으로 고른다.
    func selectPreferredPlaylist() {
        if let selectedPlaylistID, items.contains(where: { $0.playlistId == selectedPlaylistID }) { return }
        if let linkedPlaylist, linkedPlaylist.provider == selectedProvider,
           items.contains(where: { $0.playlistId == linkedPlaylist.playlistId }) {
            selectedPlaylistID = linkedPlaylist.playlistId
        } else {
            selectedPlaylistID = items.first?.playlistId
        }
    }

    func connectSpotify() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        await catalog.connectSpotify()
        items = catalog.items
        errorMessage = catalog.errorMessage
        needsSpotifyConnection = catalog.needsSpotifyConnection
        selectPreferredPlaylist()
    }

    func retry() async {
        await load(provider: selectedProvider)
    }

    func togglePlayback() async {
        if isPlaying {
            switch selectedProvider {
            case .appleMusic:
                appleMusic.pause()
            case .spotify:
                spotifyRemote.pause()
            }
            isPlaying = false
            return
        }

        guard let selectedPlaylistID else {
            errorMessage = "먼저 재생할 플레이리스트를 선택해 주세요."
            return
        }
        await startPlayback(playlistID: selectedPlaylistID)
    }

    /// 목록에서 플레이리스트를 누르면 고르면서 바로 재생한다. 이미 재생 중인 항목이면 그대로 둔다.
    func select(_ playlistID: String) async {
        if isPlaying, selectedPlaylistID == playlistID { return }
        selectedPlaylistID = playlistID
        await startPlayback(playlistID: playlistID)
    }

    private func startPlayback(playlistID selectedPlaylistID: String) async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            switch selectedProvider {
            case .appleMusic:
                try await appleMusic.play(playlistID: selectedPlaylistID)
                isPlaying = true
            case .spotify:
                let accessToken = try await spotify.playbackAccessToken()
                guard let configuration = SpotifyPlaylistConfiguration.from() else {
                    throw PlaylistProviderError.notConfigured("Spotify Client ID 설정이 필요해요.")
                }
                try await spotifyRemote.play(
                    playlistURI: "spotify:playlist:\(selectedPlaylistID)",
                    accessToken: accessToken,
                    configuration: configuration
                )
                isPlaying = true
            }
        } catch {
            isPlaying = false
            errorMessage = (error as? LocalizedError)?.errorDescription ?? "음악을 재생하지 못했어요."
        }
    }
}

@MainActor
private struct AppleMusicPlaybackService {
    private let player = ApplicationMusicPlayer.shared

    func play(playlistID: String) async throws {
        let authorization = await MusicAuthorization.request()
        guard authorization == .authorized else {
            throw PlaylistProviderError.authorizationDenied("Apple Music 사용 권한을 허용해 주세요.")
        }

        var request = MusicLibraryRequest<MusicKit.Playlist>()
        request.limit = 100
        let response = try await request.response()
        guard let playlist = response.items.first(where: { $0.id.rawValue == playlistID }) else {
            throw PlaylistProviderError.playlistLoadFailed("선택한 Apple Music 플레이리스트를 찾지 못했어요.")
        }

        player.queue = .init(for: [playlist])
        try await player.play()
    }

    func pause() {
        player.pause()
    }
}

/// Spotify 앱을 원격으로 제어해 재생한다. 앱 전체에서 연결 하나를 같이 쓴다.
///
/// Spotify 앱이 켜져 있으면 바로 연결해 재생하고, 꺼져 있으면 `authorizeAndPlayURI`로 Spotify를 깨워
/// 재생을 시작한다. Spotify가 GYMUP으로 돌려보내는 URL(`handle(_:)`)로 연결을 이어받아 이후 일시정지 등을 제어한다.
@MainActor
final class SpotifyRemotePlayer: NSObject, @preconcurrency SPTAppRemoteDelegate {
    static let shared = SpotifyRemotePlayer()

    private var appRemote: SPTAppRemote?
    private var connectCompletion: ((Bool) -> Void)?

    func play(
        playlistURI: String,
        accessToken: String,
        configuration: SpotifyPlaylistConfiguration
    ) async throws {
        let remote = remote(for: configuration)
        if !remote.isConnected {
            remote.connectionParameters.accessToken = accessToken
            if await connect(remote) == false {
                // Spotify 앱이 꺼져 있으면 연결이 실패한다. Spotify를 깨워 이 플레이리스트를 바로 재생시킨다.
                try await wakeSpotifyAndPlay(playlistURI, remote: remote)
                return
            }
        }
        guard let playerAPI = remote.playerAPI else {
            throw PlaylistProviderError.playlistLoadFailed("Spotify 재생 제어를 사용할 수 없어요.")
        }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            playerAPI.play(playlistURI) { _, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }

    func pause() {
        appRemote?.playerAPI?.pause(nil)
    }

    /// Spotify가 재생을 시작한 뒤 GYMUP으로 돌아오며 넘겨준 URL. 처리했으면 true.
    @discardableResult
    func handle(_ url: URL) -> Bool {
        guard let appRemote, url.scheme == SpotifyPlaylistConfiguration.from()?.redirectScheme,
              let parameters = appRemote.authorizationParameters(from: url) else { return false }
        if let token = parameters[SPTAppRemoteAccessTokenKey] {
            appRemote.connectionParameters.accessToken = token
            appRemote.connect()
        }
        return true
    }

    private func remote(for configuration: SpotifyPlaylistConfiguration) -> SPTAppRemote {
        if let appRemote { return appRemote }
        let sdkConfiguration = SPTConfiguration(clientID: configuration.clientID, redirectURL: configuration.redirectURI)
        let remote = SPTAppRemote(configuration: sdkConfiguration, logLevel: .error)
        remote.delegate = self
        appRemote = remote
        return remote
    }

    private func connect(_ remote: SPTAppRemote) async -> Bool {
        guard connectCompletion == nil else { return false }
        return await withCheckedContinuation { continuation in
            connectCompletion = { continuation.resume(returning: $0) }
            remote.connect()
        }
    }

    private func wakeSpotifyAndPlay(_ playlistURI: String, remote: SPTAppRemote) async throws {
        let didOpenSpotify = await withCheckedContinuation { continuation in
            remote.authorizeAndPlayURI(playlistURI) { continuation.resume(returning: $0) }
        }
        guard didOpenSpotify else {
            throw PlaylistProviderError.notConnected("Spotify 앱을 설치하면 GYMUP에서 바로 재생할 수 있어요.")
        }
    }

    private func finishConnect(_ success: Bool) {
        let callback = connectCompletion
        connectCompletion = nil
        callback?(success)
    }

    func appRemoteDidEstablishConnection(_ appRemote: SPTAppRemote) {
        finishConnect(true)
    }

    func appRemote(_ appRemote: SPTAppRemote, didDisconnectWithError error: Error?) {
        finishConnect(false)
    }

    func appRemote(_ appRemote: SPTAppRemote, didFailConnectionAttemptWithError error: Error?) {
        finishConnect(false)
    }
}
