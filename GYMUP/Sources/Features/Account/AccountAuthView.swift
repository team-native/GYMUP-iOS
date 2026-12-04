import SwiftUI

/// 이메일·비밀번호 로그인과 회원가입 화면. 서버 기록을 쓰려면 이 화면을 먼저 거친다.
struct AccountAuthView: View {
    @State private var form: AccountAuthFormModel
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: GymupSpacing.xLarge) {
                header
                GymupSegmentedControl(selection: $form.mode)
                    .accessibilityIdentifier("account.mode")
                fields
                if let errorMessage = form.errorMessage {
                    Text(errorMessage)
                        .font(GymupTypography.uiMedium)
                        .foregroundStyle(GymupColors.critical)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.gymupContent)
                        .accessibilityIdentifier("account.error")
                }
                submitButton
            }
            .padding(.horizontal, 20)
            .padding(.top, 56)
            .padding(.bottom, GymupSpacing.xxLarge)
            .animation(GymupMotion.standard, value: form.mode)
            .animation(GymupMotion.standard, value: form.errorMessage)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(GymupColors.canvas.ignoresSafeArea())
        .onChange(of: form.errorMessage) { _, message in
            guard message != nil else { return }
            GymupHaptics.play(.error)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: GymupSpacing.small) {
            Text("GYMUP")
                .font(GymupTypography.display)
                .foregroundStyle(GymupColors.accent)
            Text(form.mode == .signIn ? "기록을 이어가려면\n로그인해 주세요" : "계정을 만들고\n기록을 쌓아 보세요")
                .font(GymupTypography.homeTitle)
                .lineSpacing(OnboardingProgress.titleLineSpacing)
                .foregroundStyle(GymupColors.primaryText)
                .contentTransition(.opacity)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: GymupSpacing.large) {
            AccountInputField(title: "이메일", hint: nil) {
                TextField("name@example.com", text: $form.email)
                    .keyboardType(.emailAddress)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .email)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .password }
                    .accessibilityIdentifier("account.email")
            }

            AccountInputField(title: "비밀번호", hint: form.passwordHint) {
                SecureField(form.mode == .register ? "12자 이상" : "비밀번호", text: $form.password)
                    .textContentType(form.mode == .register ? .newPassword : .password)
                    .focused($focusedField, equals: .password)
                    .submitLabel(form.mode == .register ? .next : .go)
                    .onSubmit {
                        if form.mode == .register {
                            focusedField = .confirmation
                        } else {
                            submit()
                        }
                    }
                    .accessibilityIdentifier("account.password")
            }

            if form.mode == .register {
                AccountInputField(title: "비밀번호 확인", hint: form.confirmationHint) {
                    SecureField("한 번 더 입력", text: $form.passwordConfirmation)
                        .textContentType(.newPassword)
                        .focused($focusedField, equals: .confirmation)
                        .submitLabel(.go)
                        .onSubmit { submit() }
                        .accessibilityIdentifier("account.passwordConfirmation")
                }
                .transition(.gymupContent)
            }
        }
    }

    private var submitButton: some View {
        Button(action: submit) {
            ZStack {
                if form.isSubmitting {
                    ProgressView().tint(.white)
                } else {
                    Text(form.mode.rawValue)
                        .font(GymupTypography.headline)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .foregroundStyle(.white)
            .background(GymupColors.accent, in: RoundedRectangle(cornerRadius: GymupRadius.medium))
        }
        .buttonStyle(.gymupPressable)
        .disabled(!form.canSubmit)
        .opacity(form.canSubmit || form.isSubmitting ? 1 : 0.45)
        .accessibilityIdentifier("account.submit")
    }

    private func submit() {
        guard form.canSubmit else { return }
        focusedField = nil
        Task { await form.submit() }
    }
}

private struct AccountInputField<Field: View>: View {
    let title: String
    let hint: String?
    @ViewBuilder let field: Field

    var body: some View {
        VStack(alignment: .leading, spacing: GymupSpacing.small) {
            Text(title)
                .font(GymupTypography.uiSemibold)
                .foregroundStyle(GymupColors.secondaryText)

            field
                .font(GymupTypography.body)
                .foregroundStyle(GymupColors.primaryText)
                .tint(GymupColors.accent)
                .padding(.horizontal, GymupSpacing.large)
                .frame(height: 52)
                .background(GymupColors.surface, in: RoundedRectangle(cornerRadius: GymupRadius.medium))
                .overlay {
                    RoundedRectangle(cornerRadius: GymupRadius.medium)
                        .strokeBorder(hint == nil ? GymupColors.separator : GymupColors.critical, lineWidth: 1)
                }
                .accessibilityLabel(title)

            if let hint {
                Text(hint)
                    .font(GymupTypography.uiCaption)
                    .foregroundStyle(GymupColors.critical)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

#Preview {
    AccountAuthView(form: AccountAuthFormModel(signIn: { _, _ in }, register: { _, _ in }))
        .preferredColorScheme(.dark)
}
