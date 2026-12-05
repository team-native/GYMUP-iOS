import SwiftUI

/// 피그마 v3/TextField. 라벨·입력 상자·도움말 순서이고, 오류면 셋 다 critical 색이 된다.
struct AccountTextField<Field: View>: View {
    let title: String
    var helper: String?
    var isError = false
    var isFocused = false
    var showsVisibilityToggle = false
    var isRevealed = false
    var onToggleVisibility: () -> Void = {}
    @ViewBuilder let field: Field

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(GymupTypography.uiCaption)
                .foregroundStyle(isError ? GymupColors.critical : GymupColors.secondaryText)

            HStack(spacing: GymupSpacing.small) {
                field
                    .font(AccountTypography.input)
                    .foregroundStyle(GymupColors.primaryText)
                    .tint(GymupColors.accent)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel(title)

                if showsVisibilityToggle {
                    Button(action: onToggleVisibility) {
                        Image("A1IconEye")
                            .renderingMode(isRevealed ? .template : .original)
                            .resizable()
                            .frame(width: 18, height: 18)
                            .foregroundStyle(GymupColors.primaryText)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, -13)
                    .accessibilityLabel(isRevealed ? "비밀번호 숨기기" : "비밀번호 보기")
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, 14)
            .frame(height: 48)
            .background(GymupColors.surface, in: RoundedRectangle(cornerRadius: GymupRadius.medium))
            .overlay {
                if isError || isFocused {
                    RoundedRectangle(cornerRadius: GymupRadius.medium)
                        .strokeBorder(isError ? GymupColors.critical : GymupColors.accent, lineWidth: 1.5)
                }
            }

            if let helper {
                Text(helper)
                    .font(GymupTypography.uiCaption)
                    .foregroundStyle(isError ? GymupColors.critical : GymupColors.tertiaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// 피그마 v3/Button(L). 진행 중이면 스피너와 "로그인 중" 같은 문구를 함께 보여 준다(A8·A9).
struct AccountPrimaryButton: View {
    let title: String
    let loadingTitle: String
    let isLoading: Bool
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: GymupSpacing.small) {
                if isLoading {
                    AccountSpinner()
                }
                Text(isLoading ? loadingTitle : title)
                    .font(AccountTypography.button)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(GymupColors.accent, in: Capsule())
            .opacity(isEnabled || isLoading ? 1 : 0.35)
        }
        .buttonStyle(.gymupPressable)
        .disabled(!isEnabled || isLoading)
    }
}

private struct AccountSpinner: View {
    @State private var isRotating = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Image("A8IconSpinner")
            .resizable()
            .frame(width: 18, height: 18)
            .rotationEffect(.degrees(isRotating ? 360 : 0))
            .animation(
                reduceMotion ? nil : .linear(duration: 0.9).repeatForever(autoreverses: false),
                value: isRotating
            )
            .onAppear { isRotating = true }
            .accessibilityHidden(true)
    }
}

/// 시도 횟수 초과 안내(A4).
struct AccountLockBanner: View {
    var body: some View {
        HStack(spacing: 10) {
            Image("A4IconLock")
                .resizable()
                .frame(width: 18, height: 18)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text("로그인 시도가 너무 많아요")
                    .font(GymupTypography.uiMedium)
                    .foregroundStyle(GymupColors.primaryText)
                Text("보안을 위해 잠시 후 다시 시도해 주세요")
                    .font(GymupTypography.uiCaption)
                    .foregroundStyle(GymupColors.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .overlay {
            RoundedRectangle(cornerRadius: 14).strokeBorder(GymupColors.critical, lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("account.locked")
    }
}

/// 로그인 화면 상단의 바벨 로고(v3/Equipment + GYMUP).
struct AccountLogo: View {
    var body: some View {
        VStack(spacing: 7.2) {
            Image("O1Equipment")
                .resizable()
                .scaledToFit()
                .frame(width: 88, height: 44)
            Text("GYMUP")
                .font(.custom("BarlowCondensed-Black", size: 16))
                .tracking(-0.11)
                .foregroundStyle(GymupColors.primaryText)
            RoundedRectangle(cornerRadius: 0.8)
                .fill(GymupColors.accent)
                .frame(width: 12.8, height: 1.6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("짐업")
    }
}

/// "아직 계정이 없나요? 회원가입" 같은 화면 전환 링크.
struct AccountSwitchLink: View {
    let prompt: String
    let action: String
    let perform: () -> Void

    var body: some View {
        Button(action: perform) {
            HStack(spacing: 6) {
                Text(prompt)
                    .font(GymupTypography.uiMedium)
                    .foregroundStyle(GymupColors.secondaryText)
                Text(action)
                    .font(GymupTypography.uiBold)
                    .foregroundStyle(GymupColors.brandText)
            }
            .frame(minHeight: 32)
            .contentShape(Rectangle())
        }
        .buttonStyle(.gymupPressable)
    }
}

enum AccountTypography {
    static let input = Font.custom("GothicA1-Medium", size: 14)
    static let button = Font.custom("GothicA1-Bold", size: 16)
    static let link = Font.custom("GothicA1-Bold", size: 12)
}
