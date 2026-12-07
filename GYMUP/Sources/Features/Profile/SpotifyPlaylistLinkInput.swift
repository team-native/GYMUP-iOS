import SwiftUI

/// Spotify 계정 연결 없이 공유 링크로 플레이리스트를 고르는 입력 칸.
/// 링크를 확인하면 `onResolved`로 루틴에 연결할 항목을 넘긴다(저장은 화면 아래 '루틴에 연결'에서 한다).
struct SpotifyPlaylistLinkInput: View {
    var resolver = SpotifyPlaylistLinkResolver()
    let onResolved: (PlaylistCatalogItem) -> Void

    @State private var text = ""
    @State private var isResolving = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: GymupSpacing.medium) {
            Text("Spotify 앱에서 플레이리스트 ⋯ → 공유 → 링크 복사 후 붙여 넣어 주세요. 운동 중 음악 버튼을 누르면 Spotify 앱에서 열려요.")
                .font(GymupTypography.caption)
                .foregroundStyle(GymupColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: GymupSpacing.small) {
                TextField("https://open.spotify.com/playlist/…", text: $text)
                    .font(GymupTypography.callout)
                    .foregroundStyle(GymupColors.primaryText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .submitLabel(.done)
                    .onSubmit(resolve)
                    .padding(.horizontal, GymupSpacing.medium)
                    .frame(minHeight: 48)
                    .background(GymupColors.surface, in: RoundedRectangle(cornerRadius: GymupRadius.medium))
                    .overlay {
                        RoundedRectangle(cornerRadius: GymupRadius.medium)
                            .strokeBorder(GymupColors.separator, lineWidth: 1)
                    }
                    .accessibilityLabel("Spotify 플레이리스트 링크")
                    .accessibilityIdentifier("playlist.spotify.link")

                // 시스템 붙여넣기 버튼이라 '붙여넣기 허용' 알림이 뜨지 않는다.
                PasteButton(payloadType: String.self) { strings in
                    guard let pasted = strings.first else { return }
                    Task { @MainActor in
                        text = pasted
                        resolve()
                    }
                }
                .labelStyle(.iconOnly)
                .buttonBorderShape(.capsule)
                .tint(GymupColors.elevatedSurface)
                .accessibilityIdentifier("playlist.spotify.paste")
            }

            Button(action: resolve) {
                HStack(spacing: GymupSpacing.small) {
                    if isResolving { ProgressView().controlSize(.small).tint(GymupColors.primaryText) }
                    Text(isResolving ? "확인 중" : "링크 확인")
                        .font(ProfileTypography.action)
                }
                .foregroundStyle(GymupColors.primaryText)
                .frame(maxWidth: .infinity, minHeight: 44)
                .overlay { Capsule().strokeBorder(GymupColors.border, lineWidth: 1) }
                .contentShape(Capsule())
            }
            .buttonStyle(.gymupPressable)
            .disabled(isResolving || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityIdentifier("playlist.spotify.resolve")

            if let errorMessage {
                Text(errorMessage)
                    .font(GymupTypography.caption)
                    .foregroundStyle(GymupColors.critical)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("playlist.spotify.link-error")
            }
        }
    }

    private func resolve() {
        guard !isResolving else { return }
        isResolving = true
        errorMessage = nil
        Task { @MainActor in
            defer { isResolving = false }
            do {
                onResolved(try await resolver.resolve(text))
            } catch {
                errorMessage = (error as? LocalizedError)?.errorDescription ?? "링크를 확인하지 못했어요."
            }
        }
    }
}

#Preview {
    SpotifyPlaylistLinkInput { _ in }
        .padding()
        .background(GymupColors.canvas)
        .preferredColorScheme(.dark)
}
