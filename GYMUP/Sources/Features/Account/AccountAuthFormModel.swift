import Foundation
import Observation

/// 로그인·회원가입 입력값 검사와 서버 오류 문구를 맡는다.
@MainActor
@Observable
final class AccountAuthFormModel {
    enum Mode: String, CaseIterable, Hashable {
        case signIn = "로그인"
        case register = "회원가입"
    }

    /// 서버 규칙과 같다(12~128자).
    static let passwordLengthRange = 12...128

    var mode: Mode = .signIn {
        didSet {
            guard mode != oldValue else { return }
            errorMessage = nil
            passwordConfirmation = ""
        }
    }
    var email = ""
    var password = ""
    var passwordConfirmation = ""
    private(set) var isSubmitting = false
    private(set) var errorMessage: String?

    private let signIn: (String, String) async throws -> Void
    private let register: (String, String) async throws -> Void

    init(
        signIn: @escaping (String, String) async throws -> Void,
        register: @escaping (String, String) async throws -> Void
    ) {
        self.signIn = signIn
        self.register = register
    }

    convenience init(account: AccountSessionModel) {
        self.init(
            signIn: { try await account.signIn(email: $0, password: $1) },
            register: { try await account.register(email: $0, password: $1) }
        )
    }

    var trimmedEmail: String { email.trimmingCharacters(in: .whitespacesAndNewlines) }

    var isEmailValid: Bool {
        let parts = trimmedEmail.split(separator: "@", omittingEmptySubsequences: false)
        return parts.count == 2 && !parts[0].isEmpty && parts[1].contains(".") && !trimmedEmail.contains(" ")
    }

    var isPasswordLengthValid: Bool { Self.passwordLengthRange.contains(password.count) }

    var passwordsMatch: Bool { password == passwordConfirmation }

    /// 입력 중에 보여 줄 안내. 아직 비어 있는 칸에는 경고를 띄우지 않는다.
    var passwordHint: String? {
        guard mode == .register, !password.isEmpty, !isPasswordLengthValid else { return nil }
        return "비밀번호는 \(Self.passwordLengthRange.lowerBound)자 이상 \(Self.passwordLengthRange.upperBound)자 이하로 입력해 주세요."
    }

    var confirmationHint: String? {
        guard mode == .register, !passwordConfirmation.isEmpty, !passwordsMatch else { return nil }
        return "비밀번호가 서로 달라요."
    }

    var canSubmit: Bool {
        guard !isSubmitting, isEmailValid, !password.isEmpty else { return false }
        switch mode {
        case .signIn:
            return true
        case .register:
            return isPasswordLengthValid && passwordsMatch
        }
    }

    /// 성공하면 true. 실패하면 `errorMessage`에 사용자에게 보여 줄 문구를 넣는다.
    @discardableResult
    func submit() async -> Bool {
        guard canSubmit else { return false }
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        do {
            switch mode {
            case .signIn:
                try await signIn(trimmedEmail, password)
            case .register:
                try await register(trimmedEmail, password)
            }
            password = ""
            passwordConfirmation = ""
            return true
        } catch {
            errorMessage = Self.message(for: error, mode: mode)
            return false
        }
    }

    static func message(for error: Error, mode: Mode) -> String {
        if error is URLError {
            return "네트워크 연결을 확인하고 다시 시도해 주세요."
        }
        guard let apiError = error as? APIClientError else {
            return "잠시 후 다시 시도해 주세요."
        }
        switch apiError {
        case let .server(statusCode, detail):
            switch (statusCode, detail.code) {
            case (409, _), (_, "EMAIL_ALREADY_REGISTERED"):
                return "이미 가입된 이메일이에요. 로그인해 주세요."
            case (429, _), (_, "RATE_LIMITED"):
                return "시도가 너무 많아요. 잠시 후 다시 시도해 주세요."
            case (401, _), (_, "INVALID_CREDENTIALS"):
                return "이메일 또는 비밀번호가 맞지 않아요."
            case (400, _):
                return mode == .register
                    ? "이메일 형식과 비밀번호 길이(12자 이상)를 확인해 주세요."
                    : "이메일과 비밀번호를 확인해 주세요."
            default:
                return "서버에 문제가 생겼어요. 잠시 후 다시 시도해 주세요."
            }
        case let .unexpectedStatusCode(statusCode) where statusCode == 401:
            return "이메일 또는 비밀번호가 맞지 않아요."
        default:
            return "서버에 문제가 생겼어요. 잠시 후 다시 시도해 주세요."
        }
    }
}
