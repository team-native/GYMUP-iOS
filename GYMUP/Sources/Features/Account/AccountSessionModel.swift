import Foundation
import Observation

/// 화면이 보는 로그인 상태. `AuthSession`이 세션을 지우면(갱신 실패 등) 자동으로 로그아웃 상태가 된다.
@MainActor
@Observable
final class AccountSessionModel {
    private(set) var isSignedIn: Bool
    @ObservationIgnored private let session: AuthSession?
    @ObservationIgnored private var listenTask: Task<Void, Never>?

    /// 계정 로그인을 쓰지 않는 실행(Debug 개발 토큰, 서버 주소 없음)이면 session은 nil이다.
    init(session: AuthSession?) {
        self.session = session
        isSignedIn = session?.wasSignedInAtLaunch ?? false
        guard let session else { return }
        listenTask = Task { [weak self] in
            for await signedIn in session.signedInChanges {
                self?.isSignedIn = signedIn
            }
        }
    }

    /// 로그인 화면을 보여 줘야 하는지.
    var requiresSignIn: Bool { session != nil && !isSignedIn }

    /// 로그아웃 메뉴를 보여 줄지.
    var canSignOut: Bool { session != nil && isSignedIn }

    func signIn(email: String, password: String) async throws {
        guard let session else { return }
        try await session.signIn(email: email, password: password)
        isSignedIn = true
    }

    func register(email: String, password: String) async throws {
        guard let session else { return }
        try await session.register(email: email, password: password)
        isSignedIn = true
    }

    func signOut() async {
        guard let session else { return }
        isSignedIn = false
        await session.signOut()
    }

    /// 회원 탈퇴. 성공하면 로그인 화면으로 돌아간다.
    func deleteAccount() async throws {
        guard let session else { return }
        try await session.deleteAccount()
        isSignedIn = false
    }

    /// 탈퇴 실패를 사용자에게 보여 줄 문구로 바꾼다.
    static func deleteAccountFailureMessage(for error: Error) -> String {
        if error is URLError { return "네트워크 상태를 확인하고 다시 시도해 주세요." }
        switch error {
        case AuthSessionError.signedOut:
            return "로그인이 만료됐어요. 다시 로그인한 뒤 탈퇴해 주세요."
        case let APIClientError.server(statusCode, _) where statusCode == 404 || statusCode == 405,
             let APIClientError.unexpectedStatusCode(statusCode) where statusCode == 404 || statusCode == 405:
            return "아직 회원 탈퇴를 처리할 수 없어요. 잠시 후 다시 시도해 주세요."
        default:
            return "탈퇴하지 못했어요. 잠시 후 다시 시도해 주세요."
        }
    }
}
