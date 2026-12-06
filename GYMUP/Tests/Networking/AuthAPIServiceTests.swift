import Foundation
import XCTest
@testable import GYMUP

final class AuthAPIServiceTests: NetworkingTestCase {
    func testLoginSendsCredentialsWithoutBearerHeader() async throws {
        var captured: URLRequest?
        installJSONResponse(Self.tokenPairJSON) { captured = $0 }
        let service = AuthAPIService(client: try makeClient(token: "should-not-be-used"))

        let pair = try await service.login(email: "user@example.com", password: "correct-horse-battery")

        let request = try XCTUnwrap(captured)
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try requestBody(request)) as? [String: String])
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/v1/auth/login")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(body, ["email": "user@example.com", "password": "correct-horse-battery"])
        XCTAssertEqual(pair.refreshToken, "refresh-1")
    }

    func testRegisterExpectsCreatedStatus() async throws {
        installJSONResponse(Self.tokenPairJSON, statusCode: 201)
        let service = AuthAPIService(client: try makeClient(token: nil))

        let pair = try await service.register(email: "user@example.com", password: "correct-horse-battery")

        XCTAssertEqual(pair.accessToken, "access-1")
    }

    func testLogoutAcceptsEmptyNoContentResponse() async throws {
        var captured: URLRequest?
        StubURLProtocol.install { request in
            captured = request
            let response = try XCTUnwrap(
                HTTPURLResponse(url: try XCTUnwrap(request.url), statusCode: 204, httpVersion: nil, headerFields: nil)
            )
            return (response, Data())
        }
        let service = AuthAPIService(client: try makeClient(token: nil))

        try await service.logout(refreshToken: "refresh-1")

        XCTAssertEqual(captured?.url?.path, "/api/v1/auth/logout")
    }

    func testDeleteAccountSendsDeleteWithAccessToken() async throws {
        var captured: URLRequest?
        StubURLProtocol.install { request in
            captured = request
            let response = try XCTUnwrap(
                HTTPURLResponse(url: try XCTUnwrap(request.url), statusCode: 204, httpVersion: nil, headerFields: nil)
            )
            return (response, Data())
        }
        let service = AuthAPIService(client: try makeClient(token: nil))

        try await service.deleteAccount(accessToken: "access-1")

        XCTAssertEqual(captured?.httpMethod, "DELETE")
        XCTAssertEqual(captured?.url?.path, "/api/v1/users/me")
        XCTAssertEqual(captured?.value(forHTTPHeaderField: "Authorization"), "Bearer access-1")
    }

    func testUnauthorizedRequestRefreshesOnceAndRetriesWithNewToken() async throws {
        var authorizations: [String?] = []
        StubURLProtocol.install { request in
            let authorization = request.value(forHTTPHeaderField: "Authorization")
            authorizations.append(authorization)
            let accepted = authorization == "Bearer fresh"
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: accepted ? 200 : 401,
                    httpVersion: nil,
                    headerFields: ["Content-Type": "application/json"]
                )
            )
            let body = accepted
                ? #"{"result":"ok"}"#
                : #"{"detail":{"code":"UNAUTHORIZED","message":"expired"}}"#
            return (response, Data(body.utf8))
        }
        let refresher = RefreshingTokenProvider(current: "stale", refreshed: "fresh")
        let client = try makeClient(tokenProvider: refresher)

        let response: TestResponse = try await client.send(APIEndpoint(method: .get, path: "/api/v1/users/me/level"))

        let rejected = await refresher.rejectedTokens
        XCTAssertEqual(response, TestResponse(result: "ok"))
        XCTAssertEqual(authorizations, ["Bearer stale", "Bearer fresh"])
        XCTAssertEqual(rejected, ["stale"])
    }

    func testUnauthorizedAfterRetryIsReportedWithoutLooping() async throws {
        var requestCount = 0
        StubURLProtocol.install { request in
            requestCount += 1
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: 401,
                    httpVersion: nil,
                    headerFields: ["Content-Type": "application/json"]
                )
            )
            return (response, Data(#"{"detail":{"code":"UNAUTHORIZED","message":"expired"}}"#.utf8))
        }
        let client = try makeClient(tokenProvider: RefreshingTokenProvider(current: "stale", refreshed: "still-bad"))

        do {
            let _: TestResponse = try await client.send(APIEndpoint(method: .get, path: "/api/v1/users/me/level"))
            XCTFail("두 번째 401은 오류로 전달돼야 한다")
        } catch let APIClientError.server(statusCode, detail) {
            XCTAssertEqual(statusCode, 401)
            XCTAssertEqual(detail.code, "UNAUTHORIZED")
        }
        XCTAssertEqual(requestCount, 2)
    }

    private func makeClient(tokenProvider: BearerTokenProviding) throws -> APIClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return APIClient(
            environment: try APIEnvironment(baseURL: XCTUnwrap(URL(string: "https://api.example.test"))),
            session: URLSession(configuration: configuration),
            tokenProvider: tokenProvider
        )
    }

    private func requestBody(_ request: URLRequest) throws -> Data {
        if let body = request.httpBody { return body }
        let stream = try XCTUnwrap(request.httpBodyStream)
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 1_024)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            data.append(buffer, count: count)
        }
        return data
    }

    private static let tokenPairJSON: [String: Any] = [
        "userId": "user-1",
        "accessToken": "access-1",
        "refreshToken": "refresh-1",
        "tokenType": "Bearer",
        "expiresAt": "2099-01-01T00:15:00Z",
        "refreshExpiresAt": "2099-01-31T00:00:00Z"
    ]
}

private actor RefreshingTokenProvider: BearerTokenRefreshing {
    private var current: String
    private let refreshed: String
    private(set) var rejectedTokens: [String] = []

    init(current: String, refreshed: String) {
        self.current = current
        self.refreshed = refreshed
    }

    func accessToken() async throws -> String? { current }

    func refreshedAccessToken(afterRejecting rejectedToken: String) async throws -> String? {
        rejectedTokens.append(rejectedToken)
        current = refreshed
        return refreshed
    }
}
