import Foundation
import Security

/// 앱이 보관하는 로그인 세션. 서버 TokenPair에서 만료 시각을 Date로 바꿔 둔다.
struct AuthTokens: Codable, Equatable, Sendable {
    let userId: String
    let accessToken: String
    let refreshToken: String
    let accessExpiresAt: Date
    let refreshExpiresAt: Date

    init(userId: String, accessToken: String, refreshToken: String, accessExpiresAt: Date, refreshExpiresAt: Date) {
        self.userId = userId
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.accessExpiresAt = accessExpiresAt
        self.refreshExpiresAt = refreshExpiresAt
    }

    init(pair: AuthTokenPairResponse) throws {
        guard pair.tokenType.caseInsensitiveCompare("Bearer") == .orderedSame,
              !pair.accessToken.isEmpty,
              !pair.refreshToken.isEmpty,
              let accessExpiresAt = ISO8601Date.parse(pair.expiresAt),
              let refreshExpiresAt = ISO8601Date.parse(pair.refreshExpiresAt)
        else {
            throw APIClientError.invalidResponse
        }
        self.init(
            userId: pair.userId,
            accessToken: pair.accessToken,
            refreshToken: pair.refreshToken,
            accessExpiresAt: accessExpiresAt,
            refreshExpiresAt: refreshExpiresAt
        )
    }
}

enum ISO8601Date {
    static func parse(_ value: String) -> Date? {
        let options: [ISO8601DateFormatter.Options] = [
            [.withInternetDateTime, .withFractionalSeconds],
            [.withInternetDateTime]
        ]
        for formatOptions in options {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = formatOptions
            if let date = formatter.date(from: value) {
                return date
            }
        }
        return nil
    }
}

protocol AuthTokenStoring: Sendable {
    func load() -> AuthTokens?
    func save(_ tokens: AuthTokens) throws
    func clear()
}

enum AuthTokenStoreError: Error, Equatable {
    case keychain(OSStatus)
}

/// 토큰을 이 기기 Keychain에만 저장한다. 기기 백업·다른 기기로 옮겨지지 않는다.
struct KeychainAuthTokenStore: AuthTokenStoring {
    var service = "com.teamnative.gymup.auth"
    var account = "session"

    func load() -> AuthTokens? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else {
            return nil
        }
        return try? JSONDecoder().decode(AuthTokens.self, from: data)
    }

    func save(_ tokens: AuthTokens) throws {
        let data = try JSONEncoder().encode(tokens)
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        let status = SecItemUpdate(baseQuery as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            let addStatus = SecItemAdd(baseQuery.merging(attributes) { $1 } as CFDictionary, nil)
            guard addStatus == errSecSuccess else { throw AuthTokenStoreError.keychain(addStatus) }
        } else if status != errSecSuccess {
            throw AuthTokenStoreError.keychain(status)
        }
    }

    func clear() {
        SecItemDelete(baseQuery as CFDictionary)
    }

    private var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }
}
