import SwiftUI

/// 이메일 로그인(A1)과 회원가입(A2). 서버 기록을 쓰려면 이 화면을 먼저 거친다.
/// 실패 상태는 피그마 A3~A7을 따른다: 필드 오류, 잠금 배너, 이미 가입된 이메일 링크, 네트워크 오류 다이얼로그.
struct AccountAuthView: View {
    @State private var form: AccountAuthFormModel
    @State private var isPasswordRevealed = false
    @State private var isConfirmationRevealed = false
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case email
        case password
        case confirmation
    }

    init(account: AccountSessionModel) {
        _form = State(initialValue: AccountAuthFormModel(account: account))
    }

    init(form: AccountAuthFormModel) {
        _form = State(initialValue: form)
    }

    private var isRegister: Bool { form.mode == .register }

    var body: some View {
        // GeometryReader는 자식을 왼쪽 위에 고정해 둔다. 키보드가 올라와 바깥 영역이 줄어도 화면이 들썩이지 않는다.
        GeometryReader { _ in
            content
        }
        .ignoresSafeArea(.keyboard)
    }

    private var content: some View {
        VStack(spacing: 0) {
            if isRegister {
                GymupDetailNavigationBar(title: "회원가입", onBack: { form.mode = .signIn })
            }

            VStack(alignment: .leading, spacing: 28) {
                header
                if form.failure == .locked {
                    AccountLockBanner()
                        .transition(.gymupContent)
                }
                fields
                if case let .message(message) = form.failure {
                    Text(message)
                        .font(GymupTypography.uiCaption)
                        .foregroundStyle(GymupColors.critical)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("account.error")
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, isRegister ? 16 : 66)
            .padding(.bottom, GymupSpacing.xLarge)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            callToAction
        }
        // 스크롤 없이 고정된 화면. 입력칸·버튼이 아닌 곳(제목 글자, 여백 포함)을 누르면 키보드를 내린다.
        // SwiftUI 탭 제스처를 화면에 걸면 입력칸의 탭까지 가로채므로 창 수준의 UIKit 인식기를 쓴다.
        .background(KeyboardDismissTapInstaller())
        .background(GymupColors.canvas.ignoresSafeArea())
        // 키보드가 올라와도 화면이 밀리지 않게 한다. 마지막 입력칸의 '이동' 키로 바로 제출할 수 있다.
        .ignoresSafeArea(.keyboard)
        .animation(GymupMotion.standard, value: form.mode)
        .animation(GymupMotion.standard, value: form.failure)
        .onChange(of: form.failure) { _, failure in
            guard failure != nil else { return }
            GymupHaptics.play(.error)
        }
        .onChange(of: form.mode) { _, _ in
            isPasswordRevealed = false
            isConfirmationRevealed = false
        }
        .alert("서버에 연결할 수 없어요", isPresented: isShowingNetworkFailure) {
            Button("닫기", role: .cancel) { form.dismissFailure() }
            Button("다시 시도") {
                form.dismissFailure()
                submit()
            }
        } message: {
            Text("네트워크 상태를 확인하고 다시 시도해 주세요.")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: GymupSpacing.small) {
            if !isRegister {
                AccountLogo()
                Spacer().frame(height: 12)
            }
            Text(isRegister ? "GYMUP 계정 만들기" : "다시 만나서 반가워요")
                .font(GymupTypography.homeTitle)
                .foregroundStyle(GymupColors.primaryText)
                .accessibilityAddTraits(.isHeader)
            Text(isRegister ? "이메일과 비밀번호만 있으면 시작할 수 있어요" : "이메일로 로그인하고 기록을 이어가세요")
                .font(GymupTypography.uiMedium)
                .foregroundStyle(GymupColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: GymupSpacing.large) {
            emailField
            passwordField
            if isRegister {
                confirmationField
            }
        }
    }

    private var emailField: some View {
        VStack(alignment: .leading, spacing: GymupSpacing.small) {
            AccountTextField(
                title: "이메일",
                helper: form.failure == .emailTaken ? "이미 가입된 이메일이에요" : nil,
                isError: form.failure == .invalidCredentials || form.failure == .emailTaken,
                isFocused: focusedField == .email
            ) {
                TextField("", text: $form.email, prompt: placeholder("example@gymup.kr"))
                    .keyboardType(.emailAddress)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .email)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .password }
                    .accessibilityIdentifier("account.email")
            }

            if form.failure == .emailTaken {
                Button(action: form.signInWithCurrentEmail) {
                    HStack(spacing: 2) {
                        Text("이 이메일로 로그인")
                            .font(AccountTypography.link)
                            .foregroundStyle(GymupColors.brandText)
                        Image("A5IconChevronRight")
                            .resizable()
                            .frame(width: 14, height: 14)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: 28)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.gymupPressable)
                .accessibilityIdentifier("account.signInWithEmail")
            }
        }
    }

    private var passwordField: some View {
        AccountTextField(
            title: "비밀번호",
            helper: passwordHelper,
            isError: form.failure == .invalidCredentials || form.passwordHint != nil,
            isFocused: focusedField == .password,
            showsVisibilityToggle: true,
            isRevealed: isPasswordRevealed,
            onToggleVisibility: { isPasswordRevealed.toggle() },
            field: { passwordInput }
        )
    }

    private var passwordInput: some View {
        secureInput(
            text: $form.password,
            placeholder: isRegister ? "12자 이상 입력" : "비밀번호 입력",
            isRevealed: isPasswordRevealed
        )
        .textContentType(isRegister ? .newPassword : .password)
        .focused($focusedField, equals: .password)
        .submitLabel(isRegister ? .next : .go)
        .onSubmit {
            if isRegister {
                focusedField = .confirmation
            } else {
                submit()
            }
        }
        .accessibilityIdentifier("account.password")
    }

    private var confirmationField: some View {
        AccountTextField(
            title: "비밀번호 확인",
            helper: form.confirmationHint,
            isError: form.confirmationHint != nil,
            isFocused: focusedField == .confirmation,
            showsVisibilityToggle: true,
            isRevealed: isConfirmationRevealed,
            onToggleVisibility: { isConfirmationRevealed.toggle() },
            field: { confirmationInput }
        )
        .transition(.gymupContent)
    }

    private var confirmationInput: some View {
        secureInput(
            text: $form.passwordConfirmation,
            placeholder: "비밀번호 다시 입력",
            isRevealed: isConfirmationRevealed
        )
        .textContentType(.newPassword)
        .focused($focusedField, equals: .confirmation)
        .submitLabel(.go)
        .onSubmit { submit() }
        .accessibilityIdentifier("account.passwordConfirmation")
    }

    /// 로그인 실패 문구가 우선이고, 회원가입에서는 길이 안내를 항상 보여 준다.
    private var passwordHelper: String? {
        if form.failure == .invalidCredentials { return "이메일 또는 비밀번호가 맞지 않아요" }
        if let hint = form.passwordHint { return hint }
        return isRegister ? "12~128자로 입력해 주세요" : nil
    }

    private var callToAction: some View {
        VStack(spacing: 14) {
            AccountSwitchLink(
                prompt: isRegister ? "이미 계정이 있나요?" : "아직 계정이 없나요?",
                action: isRegister ? "로그인" : "회원가입"
            ) {
                focusedField = nil
                form.mode = isRegister ? .signIn : .register
            }
            .accessibilityIdentifier("account.switchMode")

            AccountPrimaryButton(
                title: isRegister ? "가입하기" : "로그인",
                loadingTitle: isRegister ? "가입 중" : "로그인 중",
                isLoading: form.isSubmitting,
                isEnabled: form.canSubmit,
                action: submit
            )
            .accessibilityIdentifier("account.submit")
        }
        .padding(.horizontal, 36)
        .padding(.vertical, GymupSpacing.small)
    }

    private var isShowingNetworkFailure: Binding<Bool> {
        Binding(
            get: { form.failure == .network },
            set: { isPresented in
                if !isPresented, form.failure == .network { form.dismissFailure() }
            }
        )
    }

    @ViewBuilder
    private func secureInput(text: Binding<String>, placeholder: String, isRevealed: Bool) -> some View {
        if isRevealed {
            TextField("", text: text, prompt: self.placeholder(placeholder))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        } else {
            SecureField("", text: text, prompt: self.placeholder(placeholder))
        }
    }

    private func placeholder(_ text: String) -> Text {
        Text(text).foregroundStyle(GymupColors.tertiaryText)
    }

    private func submit() {
        guard form.canSubmit else { return }
        focusedField = nil
        Task { await form.submit() }
    }
}

#Preview {
    AccountAuthView(form: AccountAuthFormModel(signIn: { _, _ in }, register: { _, _ in }))
        .preferredColorScheme(.dark)
}
