import Foundation

enum AuthSessionError: Error, Equatable {
    /// 저장된 로그인 세션이 없거나, 서버가 refresh token을 거절해 세션이 끝났다.
    case signedOut
}

/// 로그인 세션을 들고 API 요청에 access token을 제공한다.
///
/// - access token이 곧 만료되면 요청 전에 미리 갱신한다.
/// - 서버가 refresh token을 교체하므로 갱신은 한 번에 하나만 진행하고, 동시에 들어온 요청은 같은 결과를 기다린다.
/// - refresh token이 만료·거절되면 세션을 지우고 `signedInChanges`로 로그아웃을 알린다.
actor AuthSession: BearerTokenRefreshing {
    /// 만료까지 이보다 적게 남은 access token은 미리 갱신한다.
    static let refreshLeeway: TimeInterval = 60

    nonisolated let signedInChanges: AsyncStream<Bool>
    nonisolated let wasSignedInAtLaunch: Bool

    private let service: AuthServing
    private let store: AuthTokenStoring
    private let now: @Sendable () -> Date
    private let signedInContinuation: AsyncStream<Bool>.Continuation
    private var tokens: AuthTokens?
    private var refreshTask: Task<AuthTokens, Error>?

    init(service: AuthServing, store: AuthTokenStoring, now: @escaping @Sendable () -> Date = { Date() }) {
        self.service = service
        self.store = store
        self.now = now

        var storedTokens = store.load()
        if let stored = storedTokens, stored.refreshExpiresAt <= now() {
            store.clear()
            storedTokens = nil
        }
        tokens = storedTokens
        wasSignedInAtLaunch = storedTokens != nil

        let (stream, continuation) = AsyncStream<Bool>.makeStream(bufferingPolicy: .bufferingNewest(1))
        signedInChanges = stream
        signedInContinuation = continuation
    }

    var isSignedIn: Bool { tokens != nil }

    var currentUserID: String? { tokens?.userId }

    // MARK: - 로그인 / 회원가입 / 로그아웃

    func signIn(email: String, password: String) async throws {
        let pair = try await service.login(email: Self.normalized(email), password: password)
        try apply(AuthTokens(pair: pair))
    }

    func register(email: String, password: String) async throws {
        let pair = try await service.register(email: Self.normalized(email), password: password)
        try apply(AuthTokens(pair: pair))
    }

    /// 화면은 바로 로그아웃 상태로 바꾸고, 서버 세션 폐기는 실패해도 무시한다.
    func signOut() async {
        guard let refreshToken = tokens?.refreshToken else { return }
        clearSession()
        try? await service.logout(refreshToken: refreshToken)
    }

    /// 서버에서 계정을 지운 뒤에만 이 기기의 세션을 지운다. 실패하면 로그인 상태를 그대로 둔다.
    func deleteAccount() async throws {
        guard let accessToken = try await accessToken() else { throw AuthSessionError.signedOut }
        try await service.deleteAccount(accessToken: accessToken)
        clearSession()
    }

    // MARK: - BearerTokenRefreshing

    func accessToken() async throws -> String? {
        guard let tokens else { return nil }
        if tokens.accessExpiresAt.timeIntervalSince(now()) > Self.refreshLeeway {
            return tokens.accessToken
        }
        return try await refreshedTokens().accessToken
    }

    func refreshedAccessToken(afterRejecting rejectedToken: String) async throws -> String? {
        guard let tokens else { return nil }
        // 다른 요청이 이미 갱신했다면 새 토큰을 그대로 쓴다.
        if tokens.accessToken != rejectedToken {
            return tokens.accessToken
        }
        return try await refreshedTokens().accessToken
    }

    // MARK: - 갱신

    private func refreshedTokens() async throws -> AuthTokens {
        if let refreshTask {
            return try await refreshTask.value
        }
        guard let current = tokens else { throw AuthSessionError.signedOut }

        let task = Task { try await self.performRefresh(from: current) }
        refreshTask = task
        defer { refreshTask = nil }
        return try await task.value
    }

    private func performRefresh(from current: AuthTokens) async throws -> AuthTokens {
        guard current.refreshExpiresAt > now() else {
            clearSession()
            throw AuthSessionError.signedOut
        }

        do {
            let refreshed = try AuthTokens(pair: await service.refresh(refreshToken: current.refreshToken))
            try apply(refreshed)
            return refreshed
        } catch let error as APIClientError where Self.isRejectedRefresh(error) {
            clearSession()
            throw AuthSessionError.signedOut
        }
    }

    /// 401·400은 refresh token 자체가 거절된 것이라 다시 시도해도 소용없다. 네트워크 오류는 세션을 남겨 둔다.
    private static func isRejectedRefresh(_ error: APIClientError) -> Bool {
        switch error {
        case let .server(statusCode, _), let .unexpectedStatusCode(statusCode):
            return statusCode == 400 || statusCode == 401
        default:
            return false
        }
    }

    private func apply(_ newTokens: AuthTokens) throws {
        let wasSignedIn = tokens != nil
        tokens = newTokens
        // Keychain 저장이 실패해도 이번 실행 동안은 메모리 세션으로 계속 쓴다.
        try? store.save(newTokens)
        if !wasSignedIn {
            signedInContinuation.yield(true)
        }
    }

    private func clearSession() {
        guard tokens != nil else { return }
        tokens = nil
        store.clear()
        signedInContinuation.yield(false)
    }

    private static func normalized(_ email: String) -> String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}

/// 테스트와 계정 로그인을 끈 실행에서 쓰는 메모리 저장소.
final class InMemoryAuthTokenStore: AuthTokenStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var tokens: AuthTokens?

    init(tokens: AuthTokens? = nil) {
        self.tokens = tokens
    }

    func load() -> AuthTokens? {
        lock.withLock { tokens }
    }

    func save(_ tokens: AuthTokens) throws {
        lock.withLock { self.tokens = tokens }
    }

    func clear() {
        lock.withLock { tokens = nil }
    }
}
