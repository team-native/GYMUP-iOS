import Foundation
import Observation
import SpotifyiOS

/// Spotify 앱이 알려 준 재생 상태. 화면의 재생/일시정지 표시는 이 값을 따른다.
@Observable
@MainActor
final class SpotifyPlaybackState {
    enum Command: Equatable {
        /// 멈춘 같은 플레이리스트를 멈춘 곳부터 이어서 재생
        case resume
        /// 플레이리스트를 처음부터 재생
        case play
    }

    private(set) var isPaused = true
    private(set) var contextURI: String?

    var isPlaying: Bool { !isPaused && contextURI != nil }

    /// 같은 플레이리스트가 멈춰 있으면 이어서, 아니면 처음부터 재생한다.
    func command(for playlistURI: String) -> Command {
        isPaused && contextURI == playlistURI ? .resume : .play
    }

    func update(isPaused: Bool, contextURI: String?) {
        self.isPaused = isPaused
        self.contextURI = contextURI
    }
}

/// Spotify 앱을 원격으로 제어해 재생한다. 앱 전체에서 연결 하나를 같이 쓴다.
///
/// Spotify 앱이 켜져 있으면 바로 연결해 재생하고, 꺼져 있으면 `authorizeAndPlayURI`로 Spotify를 깨워
/// 재생을 시작한다. Spotify가 GYMUP으로 돌려보내는 URL(`handle(_:)`)로 연결을 이어받는다.
/// Spotify로 넘어갔다 오거나 백그라운드에 다녀오면 연결이 끊기므로, 명령을 보내기 전에 다시 연결한다.
@MainActor
final class SpotifyRemotePlayer: NSObject,
    @preconcurrency SPTAppRemoteDelegate,
    @preconcurrency SPTAppRemotePlayerStateDelegate {
    static let shared = SpotifyRemotePlayer()

    let state = SpotifyPlaybackState()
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
                state.update(isPaused: false, contextURI: playlistURI)
                return
            }
        }
        let playerAPI = try playerAPI(of: remote)
        switch state.command(for: playlistURI) {
        case .resume:
            try await send { playerAPI.resume($0) }
        case .play:
            try await send { playerAPI.play(playlistURI, callback: $0) }
        }
        state.update(isPaused: false, contextURI: playlistURI)
    }

    /// 연결이 끊겼으면 다시 연결한 뒤 멈춘다. 연결할 수 없으면 오류를 던져 화면이 멈춘 척하지 않게 한다.
    func pause() async throws {
        guard let remote = appRemote else {
            throw PlaylistProviderError.notConnected("Spotify와 연결되어 있지 않아요. Spotify 앱에서 멈춰 주세요.")
        }
        if !remote.isConnected, await connect(remote) == false {
            throw PlaylistProviderError.notConnected("Spotify와 연결이 끊겼어요. Spotify 앱에서 멈춰 주세요.")
        }
        let playerAPI = try playerAPI(of: remote)
        try await send { playerAPI.pause($0) }
        state.update(isPaused: true, contextURI: state.contextURI)
    }

    /// 화면이 다시 보일 때 끊긴 연결을 조용히 되살려 실제 재생 상태를 받아 온다. Spotify 앱을 깨우지는 않는다.
    func reconnectIfPossible() async {
        guard let remote = appRemote, !remote.isConnected,
              remote.connectionParameters.accessToken != nil else { return }
        _ = await connect(remote)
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

    private func playerAPI(of remote: SPTAppRemote) throws -> SPTAppRemotePlayerAPI {
        guard let playerAPI = remote.playerAPI else {
            throw PlaylistProviderError.playlistLoadFailed("Spotify 재생 제어를 사용할 수 없어요.")
        }
        return playerAPI
    }

    private func send(_ command: (@escaping SPTAppRemoteCallback) -> Void) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            command { _, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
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

    /// 연결되면 재생 상태를 구독하고 지금 상태를 한 번 받아 온다.
    private func subscribeToPlayerState(_ appRemote: SPTAppRemote) {
        guard let playerAPI = appRemote.playerAPI else { return }
        playerAPI.delegate = self
        playerAPI.subscribe(toPlayerState: nil)
        playerAPI.getPlayerState { [weak self] result, _ in
            guard let playerState = result as? SPTAppRemotePlayerState else { return }
            Task { @MainActor in self?.apply(playerState) }
        }
    }

    private func apply(_ playerState: SPTAppRemotePlayerState) {
        state.update(isPaused: playerState.isPaused, contextURI: playerState.contextURI.absoluteString)
    }

    func appRemoteDidEstablishConnection(_ appRemote: SPTAppRemote) {
        subscribeToPlayerState(appRemote)
        finishConnect(true)
    }

    func appRemote(_ appRemote: SPTAppRemote, didDisconnectWithError error: Error?) {
        finishConnect(false)
    }

    func appRemote(_ appRemote: SPTAppRemote, didFailConnectionAttemptWithError error: Error?) {
        finishConnect(false)
    }

    func playerStateDidChange(_ playerState: SPTAppRemotePlayerState) {
        apply(playerState)
    }
}
