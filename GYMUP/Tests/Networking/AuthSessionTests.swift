import Foundation
import XCTest
@testable import GYMUP

final class AuthSessionTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testSignInStoresTokensAndNormalizesEmail() async throws {
        let service = FakeAuthService(now: now)
        let store = InMemoryAuthTokenStore()
        let session = makeSession(service: service, store: store)

        try await session.signIn(email: "  User@Example.COM ", password: "correct-horse-battery")

        let loginEmails = await service.loginEmails
        let isSignedIn = await session.isSignedIn
        let accessToken = try await session.accessToken()
        XCTAssertEqual(loginEmails, ["user@example.com"])
        XCTAssertTrue(isSignedIn)
        XCTAssertEqual(store.load()?.accessToken, "access-1")
        XCTAssertEqual(accessToken, "access-1")
    }

    func testRestoresStoredSessionAndDropsExpiredRefreshSession() {
        let validStore = InMemoryAuthTokenStore(tokens: makeTokens(access: "a", refresh: "r", accessIn: 600, refreshIn: 3_600))
        let restored = makeSession(service: FakeAuthService(now: now), store: validStore)
        XCTAssertTrue(restored.wasSignedInAtLaunch)

        let expiredStore = InMemoryAuthTokenStore(tokens: makeTokens(access: "a", refresh: "r", accessIn: -60, refreshIn: -1))
        let expired = makeSession(service: FakeAuthService(now: now), store: expiredStore)
        XCTAssertFalse(expired.wasSignedInAtLaunch)
        XCTAssertNil(expiredStore.load())
    }

    func testExpiringAccessTokenIsRefreshedOnceForConcurrentRequests() async throws {
        let service = FakeAuthService(now: now, refreshDelay: .milliseconds(50))
        let store = InMemoryAuthTokenStore(tokens: makeTokens(access: "old", refresh: "refresh-0", accessIn: 10, refreshIn: 3_600))
        let session = makeSession(service: service, store: store)

        async let first = session.accessToken()
        async let second = session.accessToken()
        async let third = session.accessToken()
        let tokens = try await [first, second, third]

        let refreshedWith = await service.refreshedWith
        XCTAssertEqual(refreshedWith, ["refresh-0"])
        XCTAssertEqual(tokens, ["access-1", "access-1", "access-1"])
        XCTAssertEqual(store.load()?.refreshToken, "refresh-1")
    }

    func testRejectedTokenRefreshesButAlreadyRotatedTokenIsReused() async throws {
        let service = FakeAuthService(now: now)
        let store = InMemoryAuthTokenStore(tokens: makeTokens(access: "old", refresh: "refresh-0", accessIn: 600, refreshIn: 3_600))
        let session = makeSession(service: service, store: store)

        let refreshed = try await session.refreshedAccessToken(afterRejecting: "old")
        let reused = try await session.refreshedAccessToken(afterRejecting: "old")

        let refreshCount = await service.refreshedWith.count
        XCTAssertEqual(refreshed, "access-1")
        XCTAssertEqual(reused, "access-1")
        XCTAssertEqual(refreshCount, 1)
    }

    func testRejectedRefreshTokenSignsOut() async throws {
        let rejection = APIClientError.server(
            statusCode: 401,
            detail: ServerErrorDetail(code: "INVALID_REFRESH_TOKEN", message: "revoked")
        )
        let service = FakeAuthService(now: now, refreshFailure: rejection)
        let store = InMemoryAuthTokenStore(tokens: makeTokens(access: "old", refresh: "refresh-0", accessIn: 0, refreshIn: 3_600))
        let session = makeSession(service: service, store: store)
        var changes = session.signedInChanges.makeAsyncIterator()

        do {
            _ = try await session.accessToken()
            XCTFail("갱신이 거절되면 오류를 던져야 한다")
        } catch {
            XCTAssertEqual(error as? AuthSessionError, .signedOut)
        }

        let change = await changes.next()
        let isSignedIn = await session.isSignedIn
        XCTAssertEqual(change, false)
        XCTAssertFalse(isSignedIn)
        XCTAssertNil(store.load())
    }

    func testNetworkFailureDuringRefreshKeepsSession() async throws {
        let service = FakeAuthService(now: now, refreshFailure: URLError(.notConnectedToInternet))
        let store = InMemoryAuthTokenStore(tokens: makeTokens(access: "old", refresh: "refresh-0", accessIn: 0, refreshIn: 3_600))
        let session = makeSession(service: service, store: store)

        do {
            _ = try await session.accessToken()
            XCTFail("네트워크 오류는 그대로 전달돼야 한다")
        } catch {
            XCTAssertTrue(error is URLError)
        }

        let isSignedIn = await session.isSignedIn
        XCTAssertTrue(isSignedIn)
        XCTAssertEqual(store.load()?.refreshToken, "refresh-0")
    }

    func testSignOutClearsLocallyAndRevokesOnServer() async throws {
        let service = FakeAuthService(now: now)
        let store = InMemoryAuthTokenStore(tokens: makeTokens(access: "a", refresh: "refresh-0", accessIn: 600, refreshIn: 3_600))
        let session = makeSession(service: service, store: store)

        await session.signOut()

        let loggedOut = await service.loggedOutWith
        let accessToken = try await session.accessToken()
        XCTAssertEqual(loggedOut, ["refresh-0"])
        XCTAssertNil(store.load())
        XCTAssertNil(accessToken)
    }

    func testTokenPairRejectsNonBearerOrBadDates() {
        let good = makePair(tokenType: "Bearer", expiresAt: "2026-12-04T06:15:00Z")
        XCTAssertNoThrow(try AuthTokens(pair: good))
        XCTAssertThrowsError(try AuthTokens(pair: makePair(tokenType: "Basic", expiresAt: "2026-12-04T06:15:00Z")))
        XCTAssertThrowsError(try AuthTokens(pair: makePair(tokenType: "Bearer", expiresAt: "tomorrow")))
    }

    private func makeSession(service: FakeAuthService, store: InMemoryAuthTokenStore) -> AuthSession {
        let fixedNow = now
        return AuthSession(service: service, store: store, now: { fixedNow })
    }

    private func makePair(tokenType: String, expiresAt: String) -> AuthTokenPairResponse {
        AuthTokenPairResponse(
            userId: "u",
            accessToken: "a",
            refreshToken: "r",
            tokenType: tokenType,
            expiresAt: expiresAt,
            refreshExpiresAt: "2027-01-03T06:00:00.123Z"
        )
    }

    private func makeTokens(access: String, refresh: String, accessIn: TimeInterval, refreshIn: TimeInterval) -> AuthTokens {
        AuthTokens(
            userId: "user-1",
            accessToken: access,
            refreshToken: refresh,
            accessExpiresAt: now.addingTimeInterval(accessIn),
            refreshExpiresAt: now.addingTimeInterval(refreshIn)
        )
    }
}

private actor FakeAuthService: AuthServing {
    private let now: Date
    private let refreshDelay: Duration
    private let refreshFailure: Error?
    private var issued = 0
    private(set) var loginEmails: [String] = []
    private(set) var refreshedWith: [String] = []
    private(set) var loggedOutWith: [String] = []

    init(now: Date, refreshDelay: Duration = .zero, refreshFailure: Error? = nil) {
        self.now = now
        self.refreshDelay = refreshDelay
        self.refreshFailure = refreshFailure
    }

    func register(email: String, password: String) async throws -> AuthTokenPairResponse {
        loginEmails.append(email)
        return nextPair()
    }

    func login(email: String, password: String) async throws -> AuthTokenPairResponse {
        loginEmails.append(email)
        return nextPair()
    }

    func refresh(refreshToken: String) async throws -> AuthTokenPairResponse {
        refreshedWith.append(refreshToken)
        if refreshDelay > .zero {
            try await Task.sleep(for: refreshDelay)
        }
        if let refreshFailure {
            throw refreshFailure
        }
        return nextPair()
    }

    func logout(refreshToken: String) async throws {
        loggedOutWith.append(refreshToken)
    }

    private func nextPair() -> AuthTokenPairResponse {
        issued += 1
        let formatter = ISO8601DateFormatter()
        return AuthTokenPairResponse(
            userId: "user-1",
            accessToken: "access-\(issued)",
            refreshToken: "refresh-\(issued)",
            tokenType: "Bearer",
            expiresAt: formatter.string(from: now.addingTimeInterval(900)),
            refreshExpiresAt: formatter.string(from: now.addingTimeInterval(2_592_000))
        )
    }
}
