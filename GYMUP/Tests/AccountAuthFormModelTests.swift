import Foundation
import XCTest
@testable import GYMUP

@MainActor
final class AccountAuthFormModelTests: XCTestCase {
    func testSignInNeedsValidEmailAndAnyPassword() {
        let form = makeForm()
        form.email = "not-an-email"
        form.password = "x"
        XCTAssertFalse(form.canSubmit)

        form.email = " user@example.com "
        XCTAssertTrue(form.canSubmit)
    }

    func testRegisterNeedsServerPasswordLengthAndMatchingConfirmation() {
        let form = makeForm()
        form.mode = .register
        form.email = "user@example.com"
        form.password = "short"
        form.passwordConfirmation = "short"
        XCTAssertFalse(form.canSubmit)
        XCTAssertEqual(form.passwordHint, "12자 이상 입력해 주세요 (지금 5자)")

        form.password = "correct-horse-battery"
        form.passwordConfirmation = "correct-horse-batterx"
        XCTAssertFalse(form.canSubmit)
        XCTAssertEqual(form.confirmationHint, "비밀번호가 일치하지 않아요")

        form.passwordConfirmation = "correct-horse-battery"
        XCTAssertTrue(form.canSubmit)
        XCTAssertNil(form.passwordHint)
        XCTAssertNil(form.confirmationHint)
    }

    func testPasswordHintReportsUpperLimit() {
        let form = makeForm()
        form.mode = .register
        form.password = String(repeating: "a", count: 129)
        XCTAssertEqual(form.passwordHint, "128자 이하로 입력해 주세요 (지금 129자)")
    }

    func testSubmitSendsTrimmedEmailAndClearsPasswordOnSuccess() async {
        var receivedEmails: [String] = []
        let form = AccountAuthFormModel(
            signIn: { email, _ in receivedEmails.append(email) },
            register: { _, _ in XCTFail("로그인 모드에서는 회원가입을 부르지 않는다") }
        )
        form.email = "  user@example.com "
        form.password = "correct-horse-battery"

        let succeeded = await form.submit()

        XCTAssertTrue(succeeded)
        XCTAssertEqual(receivedEmails, ["user@example.com"])
        XCTAssertEqual(form.password, "")
        XCTAssertNil(form.failure)
    }

    func testInvalidCredentialsKeepsPasswordAndClearsOnEdit() async {
        let form = AccountAuthFormModel(
            signIn: { _, _ in
                throw APIClientError.server(
                    statusCode: 401,
                    detail: ServerErrorDetail(code: "INVALID_CREDENTIALS", message: "Email or password is incorrect")
                )
            },
            register: { _, _ in }
        )
        form.email = "user@example.com"
        form.password = "wrong-password-123"

        let succeeded = await form.submit()

        XCTAssertFalse(succeeded)
        XCTAssertEqual(form.failure, .invalidCredentials)
        XCTAssertEqual(form.password, "wrong-password-123")

        form.password = "wrong-password-1234"
        XCTAssertNil(form.failure)
    }

    func testFailureMapping() {
        func server(_ status: Int, _ code: String) -> APIClientError {
            .server(statusCode: status, detail: ServerErrorDetail(code: code, message: ""))
        }
        XCTAssertEqual(
            AccountAuthFormModel.failure(for: server(409, "EMAIL_ALREADY_REGISTERED"), mode: .register),
            .emailTaken
        )
        XCTAssertEqual(AccountAuthFormModel.failure(for: server(429, "RATE_LIMITED"), mode: .signIn), .locked)
        XCTAssertEqual(
            AccountAuthFormModel.failure(for: URLError(.notConnectedToInternet), mode: .signIn),
            .network
        )
        XCTAssertEqual(
            AccountAuthFormModel.failure(for: server(500, "INTERNAL"), mode: .signIn),
            .message("서버에 문제가 생겼어요. 잠시 후 다시 시도해 주세요.")
        )
    }

    func testLockedFailureSurvivesEditing() async {
        let form = AccountAuthFormModel(
            signIn: { _, _ in
                throw APIClientError.server(statusCode: 429, detail: ServerErrorDetail(code: "RATE_LIMITED", message: ""))
            },
            register: { _, _ in }
        )
        form.email = "user@example.com"
        form.password = "anything"
        await form.submit()

        form.password = "anything-else"
        XCTAssertEqual(form.failure, .locked)
    }

    func testSignInWithCurrentEmailKeepsEmail() async {
        let form = AccountAuthFormModel(
            signIn: { _, _ in },
            register: { _, _ in
                throw APIClientError.server(
                    statusCode: 409,
                    detail: ServerErrorDetail(code: "EMAIL_ALREADY_REGISTERED", message: "")
                )
            }
        )
        form.mode = .register
        form.email = "user@example.com"
        form.password = "correct-horse-battery"
        form.passwordConfirmation = "correct-horse-battery"
        await form.submit()
        XCTAssertEqual(form.failure, .emailTaken)

        form.signInWithCurrentEmail()

        XCTAssertEqual(form.mode, .signIn)
        XCTAssertEqual(form.email, "user@example.com")
        XCTAssertEqual(form.password, "")
        XCTAssertNil(form.failure)
    }

    func testSwitchingModeClearsFailureAndConfirmation() async {
        let form = AccountAuthFormModel(
            signIn: { _, _ in throw URLError(.timedOut) },
            register: { _, _ in }
        )
        form.email = "user@example.com"
        form.password = "anything"
        await form.submit()
        XCTAssertEqual(form.failure, .network)

        form.mode = .register
        form.passwordConfirmation = "x"
        form.mode = .signIn

        XCTAssertNil(form.failure)
        XCTAssertEqual(form.passwordConfirmation, "")
    }

    private func makeForm() -> AccountAuthFormModel {
        AccountAuthFormModel(signIn: { _, _ in }, register: { _, _ in })
    }
}
