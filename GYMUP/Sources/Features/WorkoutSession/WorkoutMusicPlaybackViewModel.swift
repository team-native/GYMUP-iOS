import Foundation
import MusicKit
import Observation

@Observable
@MainActor
final class WorkoutMusicPlaybackViewModel {
    private let catalog = PlaylistCatalogViewModel()
    private let spotify = SpotifyPlaylistProvider()
    private let appleMusic = AppleMusicPlaybackService()
    private let spotifyRemote = SpotifyRemotePlayer.shared

    private(set) var items: [PlaylistCatalogItem] = []
    private(set) var isLoading = false
    private var isAppleMusicPlaying = false
    private(set) var errorMessage: String?
    private(set) var needsSpotifyConnection = false
    /// Spotify 계정 연결이 없으면(일반 사용자) 앱 안에서 재생하지 않고 Spotify 앱에서 연다.
    private(set) var opensInSpotifyApp = false
    var selectedProvider: PlaylistProvider = .appleMusic
    var selectedPlaylistID: String?
    /// 루틴에 연결된 플레이리스트. 있으면 그 서비스와 항목을 먼저 고른다.
    let linkedPlaylist: RoutinePlaylistReference?

    /// Spotify는 앱이 알려 준 실제 재생 상태를 따른다. Spotify 앱·잠금화면에서 멈춰도 맞게 보인다.
    var isPlaying: Bool {
        switch selectedProvider {
        case .appleMusic: isAppleMusicPlaying
        case .spotify: spotifyRemote.state.isPlaying
        }
    }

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

        if provider == .spotify {
            await spotifyRemote.reconnectIfPossible()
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

    /// 시트를 열 때 Spotify 연결을 조용히 되살려 실제 재생 상태(재생/일시 정지)를 맞춘다.
    func refreshPlaybackState() async {
        guard selectedProvider == .spotify else { return }
        opensInSpotifyApp = await !spotify.isConnected()
        guard !opensInSpotifyApp else { return }
        await spotifyRemote.reconnectIfPossible()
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
            await pause()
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

    private func pause() async {
        guard !isLoading else { return }
        errorMessage = nil
        switch selectedProvider {
        case .appleMusic:
            appleMusic.pause()
            isAppleMusicPlaying = false
        case .spotify:
            isLoading = true
            defer { isLoading = false }
            do {
                try await spotifyRemote.pause()
            } catch {
                errorMessage = (error as? LocalizedError)?.errorDescription ?? "Spotify를 멈추지 못했어요."
            }
        }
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
                isAppleMusicPlaying = true
            case .spotify where await !spotify.isConnected():
                opensInSpotifyApp = true
                await SpotifyPlaylistLink.open(playlistID: selectedPlaylistID)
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
            }
        } catch {
            if selectedProvider == .appleMusic { isAppleMusicPlaying = false }
            errorMessage = (error as? LocalizedError)?.errorDescription ?? "음악을 재생하지 못했어요."
        }
    }
}

@MainActor
private final class AppleMusicPlaybackService {
    private let player = ApplicationMusicPlayer.shared
    /// 지금 대기열에 올린 플레이리스트. 같은 플레이리스트를 다시 재생하면 멈춘 곳부터 이어 간다.
    private var queuedPlaylistID: String?

    func play(playlistID: String) async throws {
        if queuedPlaylistID == playlistID {
            try await player.play()
            return
        }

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
        queuedPlaylistID = playlistID
        try await player.play()
    }

    func pause() {
        player.pause()
    }
}
