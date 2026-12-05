import Foundation
import Observation

/// 로그인·회원가입 입력값 검사와 실패 상태를 맡는다. 화면은 `failure` 종류에 따라 안내 위치를 정한다.
@MainActor
@Observable
final class AccountAuthFormModel {
    enum Mode: String, CaseIterable, Hashable {
        case signIn = "로그인"
        case register = "회원가입"
    }

    /// 제출 실패. 디자인 A3·A4·A5·A7에 대응한다.
    enum Failure: Equatable {
        /// 이메일·비밀번호 불일치(A3). 어느 쪽이 틀렸는지 구분하지 않는다.
        case invalidCredentials
        /// 시도 횟수 초과(A4).
        case locked
        /// 이미 가입된 이메일(A5).
        case emailTaken
        /// 서버에 연결하지 못함(A7). 다시 시도할 수 있게 다이얼로그로 보여 준다.
        case network
        /// 그 밖의 오류. 문구를 그대로 보여 준다.
        case message(String)
    }

    /// 서버 규칙과 같다(12~128자).
    static let passwordLengthRange = 12...128

    var mode: Mode = .signIn {
        didSet {
            guard mode != oldValue else { return }
            failure = nil
            password = ""
            passwordConfirmation = ""
        }
    }
    var email = "" {
        didSet { if email != oldValue { clearFailureAfterEdit() } }
    }
    var password = "" {
        didSet { if password != oldValue { clearFailureAfterEdit() } }
    }
    var passwordConfirmation = ""
    private(set) var isSubmitting = false
    private(set) var failure: Failure?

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

    /// 회원가입 비밀번호 길이 오류(A6). 아직 비어 있는 칸에는 경고를 띄우지 않는다.
    var passwordHint: String? {
        guard mode == .register, !password.isEmpty, !isPasswordLengthValid else { return nil }
        let range = Self.passwordLengthRange
        let limit = password.count < range.lowerBound ? "\(range.lowerBound)자 이상" : "\(range.upperBound)자 이하로"
        return "\(limit) 입력해 주세요 (지금 \(password.count)자)"
    }

    var confirmationHint: String? {
        guard mode == .register, !passwordConfirmation.isEmpty, !passwordsMatch else { return nil }
        return "비밀번호가 일치하지 않아요"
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

    /// 이미 가입된 이메일 안내에서 "이 이메일로 로그인"을 누르면 이메일은 남기고 로그인으로 돌아간다.
    func signInWithCurrentEmail() {
        mode = .signIn
    }

    func dismissFailure() {
        failure = nil
    }

    /// 성공하면 true. 실패하면 `failure`에 사용자에게 보여 줄 상태를 넣는다.
    @discardableResult
    func submit() async -> Bool {
        guard canSubmit else { return false }
        isSubmitting = true
        failure = nil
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
            failure = Self.failure(for: error, mode: mode)
            return false
        }
    }

    static func failure(for error: Error, mode: Mode) -> Failure {
        if error is URLError { return .network }
        guard let apiError = error as? APIClientError else {
            return .message("잠시 후 다시 시도해 주세요.")
        }
        switch apiError {
        case let .server(statusCode, detail):
            switch (statusCode, detail.code) {
            case (409, _), (_, "EMAIL_ALREADY_REGISTERED"):
                return .emailTaken
            case (429, _), (_, "RATE_LIMITED"):
                return .locked
            case (401, _), (_, "INVALID_CREDENTIALS"):
                return .invalidCredentials
            case (400, _):
                return .message(mode == .register
                    ? "이메일 형식과 비밀번호 길이(12자 이상)를 확인해 주세요."
                    : "이메일과 비밀번호를 확인해 주세요.")
            default:
                return .message("서버에 문제가 생겼어요. 잠시 후 다시 시도해 주세요.")
            }
        case let .unexpectedStatusCode(statusCode) where statusCode == 401:
            return .invalidCredentials
        default:
            return .message("서버에 문제가 생겼어요. 잠시 후 다시 시도해 주세요.")
        }
    }

    /// 다시 입력하기 시작하면 이전 실패 표시는 지운다. 잠금 안내는 시간이 지나야 풀리므로 남긴다.
    private func clearFailureAfterEdit() {
        guard let failure, failure != .locked, failure != .network else { return }
        self.failure = nil
    }
}
