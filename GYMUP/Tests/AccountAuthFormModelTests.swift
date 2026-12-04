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
        XCTAssertNotNil(form.passwordHint)

        form.password = "correct-horse-battery"
        form.passwordConfirmation = "correct-horse-batterx"
        XCTAssertFalse(form.canSubmit)
        XCTAssertEqual(form.confirmationHint, "비밀번호가 서로 달라요.")

        form.passwordConfirmation = "correct-horse-battery"
        XCTAssertTrue(form.canSubmit)
        XCTAssertNil(form.passwordHint)
        XCTAssertNil(form.confirmationHint)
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
        XCTAssertNil(form.errorMessage)
    }

    func testServerErrorsBecomeReadableMessages() async {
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
        XCTAssertEqual(form.errorMessage, "이메일 또는 비밀번호가 맞지 않아요.")
        XCTAssertEqual(form.password, "wrong-password-123")
    }

    func testErrorMessageMapping() {
        func server(_ status: Int, _ code: String) -> APIClientError {
            .server(statusCode: status, detail: ServerErrorDetail(code: code, message: ""))
        }
        XCTAssertEqual(
            AccountAuthFormModel.message(for: server(409, "EMAIL_ALREADY_REGISTERED"), mode: .register),
            "이미 가입된 이메일이에요. 로그인해 주세요."
        )
        XCTAssertEqual(
            AccountAuthFormModel.message(for: server(429, "RATE_LIMITED"), mode: .signIn),
            "시도가 너무 많아요. 잠시 후 다시 시도해 주세요."
        )
        XCTAssertEqual(
            AccountAuthFormModel.message(for: URLError(.notConnectedToInternet), mode: .signIn),
            "네트워크 연결을 확인하고 다시 시도해 주세요."
        )
    }

    func testSwitchingModeClearsErrorAndConfirmation() async {
        let form = AccountAuthFormModel(
            signIn: { _, _ in throw URLError(.timedOut) },
            register: { _, _ in }
        )
        form.email = "user@example.com"
        form.password = "anything"
        await form.submit()
        XCTAssertNotNil(form.errorMessage)

        form.mode = .register
        form.passwordConfirmation = "x"
        form.mode = .signIn

        XCTAssertNil(form.errorMessage)
        XCTAssertEqual(form.passwordConfirmation, "")
    }

    private func makeForm() -> AccountAuthFormModel {
        AccountAuthFormModel(signIn: { _, _ in }, register: { _, _ in })
    }
}
