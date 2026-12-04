import Foundation

struct AuthCredentialsRequest: Encodable, Equatable {
    let email: String
    let password: String
}

struct AuthRefreshRequest: Encodable, Equatable {
    let refreshToken: String
}

/// 서버가 회원가입·로그인·갱신 때 돌려주는 토큰 한 쌍. 시간은 UTC ISO 8601 문자열이다.
struct AuthTokenPairResponse: Decodable, Equatable {
    let userId: String
    let accessToken: String
    let refreshToken: String
    let tokenType: String
    let expiresAt: String
    let refreshExpiresAt: String
}

protocol AuthServing: Sendable {
    func register(email: String, password: String) async throws -> AuthTokenPairResponse
    func login(email: String, password: String) async throws -> AuthTokenPairResponse
    func refresh(refreshToken: String) async throws -> AuthTokenPairResponse
    func logout(refreshToken: String) async throws
}

/// 이메일·비밀번호 인증 API. 이 요청들은 Bearer 토큰 없이 보낸다.
struct AuthAPIService: AuthServing, @unchecked Sendable {
    private let client: APIClient

    init(client: APIClient) {
        self.client = client
    }

    init(environment: APIEnvironment, session: URLSession = .shared) {
        client = APIClient(environment: environment, session: session, tokenProvider: NoBearerTokenProvider())
    }

    func register(email: String, password: String) async throws -> AuthTokenPairResponse {
        try await client.send(
            Self.endpoint("/api/v1/auth/register", expectedStatusCode: 201),
            body: AuthCredentialsRequest(email: email, password: password),
            as: AuthTokenPairResponse.self
        )
    }

    func login(email: String, password: String) async throws -> AuthTokenPairResponse {
        try await client.send(
            Self.endpoint("/api/v1/auth/login", expectedStatusCode: 200),
            body: AuthCredentialsRequest(email: email, password: password),
            as: AuthTokenPairResponse.self
        )
    }

    func refresh(refreshToken: String) async throws -> AuthTokenPairResponse {
        try await client.send(
            Self.endpoint("/api/v1/auth/refresh", expectedStatusCode: 200),
            body: AuthRefreshRequest(refreshToken: refreshToken),
            as: AuthTokenPairResponse.self
        )
    }

    func logout(refreshToken: String) async throws {
        _ = try await client.send(
            Self.endpoint("/api/v1/auth/logout", expectedStatusCode: 204),
            body: AuthRefreshRequest(refreshToken: refreshToken),
            as: EmptyResponse.self
        )
    }

    private static func endpoint(_ path: String, expectedStatusCode: Int) -> APIEndpoint {
        APIEndpoint(method: .post, path: path, requiresBearerToken: false, expectedStatusCode: expectedStatusCode)
    }
}

private struct NoBearerTokenProvider: BearerTokenProviding {
    func accessToken() async throws -> String? { nil }
}
