import Foundation

protocol BearerTokenProviding {
    func accessToken() async throws -> String?
}

/// 서버가 401로 거절한 access token을 한 번 갱신해 줄 수 있는 토큰 제공자.
protocol BearerTokenRefreshing: BearerTokenProviding {
    /// 거절된 토큰을 받아 새 access token을 돌려준다. 더 갱신할 수 없으면 nil을 돌려주거나 오류를 던진다.
    func refreshedAccessToken(afterRejecting rejectedToken: String) async throws -> String?
}

/// 본문이 없는 성공 응답(예: 204)을 받을 때 쓴다.
struct EmptyResponse: Decodable, Equatable {}

struct APIClient {
    private let environment: APIEnvironment
    private let session: URLSession
    private let tokenProvider: BearerTokenProviding
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(
        environment: APIEnvironment,
        session: URLSession = .shared,
        tokenProvider: BearerTokenProviding,
        encoder: JSONEncoder = JSONEncoder(),
        decoder: JSONDecoder = JSONDecoder()
    ) {
        self.environment = environment
        self.session = session
        self.tokenProvider = tokenProvider
        self.encoder = encoder
        self.decoder = decoder
    }

    func send<Body: Encodable, Response: Decodable>(
        _ endpoint: APIEndpoint,
        body: Body,
        as responseType: Response.Type = Response.self
    ) async throws -> Response {
        let bodyData = try encoder.encode(body)
        return try await send(endpoint, bodyData: bodyData, as: responseType)
    }

    func send<Response: Decodable>(
        _ endpoint: APIEndpoint,
        as responseType: Response.Type = Response.self
    ) async throws -> Response {
        try await send(endpoint, bodyData: nil, as: responseType)
    }

    private func send<Response: Decodable>(
        _ endpoint: APIEndpoint,
        bodyData: Data?,
        as responseType: Response.Type
    ) async throws -> Response {
        var token = try await bearerToken(for: endpoint)
        var (data, response) = try await perform(endpoint, bodyData: bodyData, token: token)

        // access token이 서버에서 거절되면 한 번만 갱신해 원래 요청을 다시 보낸다.
        if response.statusCode == 401,
           let rejectedToken = token,
           let refresher = tokenProvider as? BearerTokenRefreshing,
           let refreshedToken = try await refresher.refreshedAccessToken(afterRejecting: rejectedToken),
           !refreshedToken.isEmpty {
            token = refreshedToken
            (data, response) = try await perform(endpoint, bodyData: bodyData, token: token)
        }

        guard (200..<300).contains(response.statusCode) else {
            if let envelope = try? decoder.decode(ServerErrorEnvelope.self, from: data) {
                throw APIClientError.server(statusCode: response.statusCode, detail: envelope.detail)
            }
            throw APIClientError.unexpectedStatusCode(response.statusCode)
        }

        if let expectedStatusCode = endpoint.expectedStatusCode, response.statusCode != expectedStatusCode {
            throw APIClientError.unexpectedStatusCode(response.statusCode)
        }

        if Response.self == EmptyResponse.self, let empty = EmptyResponse() as? Response {
            return empty
        }
        return try decoder.decode(responseType, from: data)
    }

    private func bearerToken(for endpoint: APIEndpoint) async throws -> String? {
        guard endpoint.requiresBearerToken else { return nil }
        guard let token = try await tokenProvider.accessToken(), !token.isEmpty else {
            throw APIClientError.missingBearerToken
        }
        return token
    }

    private func perform(
        _ endpoint: APIEndpoint,
        bodyData: Data?,
        token: String?
    ) async throws -> (Data, HTTPURLResponse) {
        let url = try environment.url(for: endpoint)
        var request = URLRequest(url: url)
        request.httpMethod = endpoint.method.rawValue
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if let bodyData {
            request.httpBody = bodyData
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        for (name, value) in endpoint.headers {
            request.setValue(value, forHTTPHeaderField: name)
        }

        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else {
            throw APIClientError.invalidResponse
        }
        return (data, response)
    }

    /// API 서버와 같은 출처의 URL일 때만 Bearer 인증 헤더 값을 돌려준다.
    /// 외부 스토리지 같은 다른 출처에는 토큰이 새지 않도록 nil을 돌려준다.
    func bearerAuthorization(forSameOriginURL url: URL) async throws -> String? {
        guard url.isSameOrigin(as: environment.baseURL) else { return nil }
        guard let token = try await tokenProvider.accessToken(), !token.isEmpty else {
            throw APIClientError.missingBearerToken
        }
        return "Bearer \(token)"
    }
}
