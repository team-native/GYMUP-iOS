import Foundation

struct APIEnvironment: Equatable {
    let baseURL: URL

    init(baseURL: URL) throws {
        guard
            let scheme = baseURL.scheme?.lowercased(),
            ["http", "https"].contains(scheme),
            baseURL.host != nil,
            baseURL.user == nil,
            baseURL.password == nil,
            baseURL.query == nil,
            baseURL.fragment == nil
        else {
            throw APIClientError.invalidBaseURL
        }

        self.baseURL = baseURL
    }

    func url(for endpoint: APIEndpoint) throws -> URL {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            throw APIClientError.invalidBaseURL
        }

        let basePath = components.path.hasSuffix("/") ? String(components.path.dropLast()) : components.path
        let endpointPath = endpoint.path.hasPrefix("/") ? endpoint.path : "/\(endpoint.path)"
        components.path = "\(basePath)\(endpointPath)"

        if !endpoint.queryItems.isEmpty {
            components.queryItems = (components.queryItems ?? []) + endpoint.queryItems
        }

        guard let url = components.url else {
            throw APIClientError.invalidURL
        }
        return url
    }
}

extension URL {
    /// scheme·host·포트(생략 시 기본 포트)가 모두 같으면 같은 출처로 본다.
    func isSameOrigin(as other: URL) -> Bool {
        guard let scheme = scheme?.lowercased(),
              let otherScheme = other.scheme?.lowercased(),
              let host = host?.lowercased(),
              let otherHost = other.host?.lowercased() else { return false }

        return scheme == otherScheme
            && host == otherHost
            && effectivePort == other.effectivePort
    }

    private var effectivePort: Int? {
        if let port { return port }
        switch scheme?.lowercased() {
        case "https":
            return 443
        case "http":
            return 80
        default:
            return nil
        }
    }
}
