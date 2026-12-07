import SwiftUI

/// 운동 중 음악 버튼으로 여는 시트. 이 루틴에 연결한 플레이리스트 하나만 보여 주고 재생·일시 정지만 한다.
/// 다른 플레이리스트로 바꾸는 일은 루틴 상세의 '플레이리스트 연결'에서 한다.
struct WorkoutMusicSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: WorkoutMusicPlaybackViewModel

    init(linkedPlaylist: RoutinePlaylistReference?) {
        _viewModel = State(initialValue: WorkoutMusicPlaybackViewModel(linkedPlaylist: linkedPlaylist))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            header
            if let linked = viewModel.linkedPlaylist {
                playlistCard(linked)
            } else {
                emptyState
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(GymupColors.canvas.ignoresSafeArea())
        .task { await viewModel.refreshPlaybackState() }
    }

    private var header: some View {
        HStack(alignment: .center) {
            Text("운동 음악")
                .font(GymupTypography.sectionTitle)
                .foregroundStyle(GymupColors.primaryText)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(GymupColors.secondaryText)
                    .frame(width: 32, height: 32)
                    .background(GymupColors.elevatedSurface, in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.gymupPressable)
            .accessibilityLabel("닫기")
        }
    }

    private func playlistCard(_ linked: RoutinePlaylistReference) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                Image("R2IconMusic")
                    .renderingMode(.template)
                    .resizable()
                    .frame(width: 24, height: 24)
                    .foregroundStyle(GymupColors.accent)
                    .frame(width: 56, height: 56)
                    .background(GymupColors.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 4) {
                    Text(linked.playlistName)
                        .font(GymupTypography.uiStrong)
                        .foregroundStyle(GymupColors.primaryText)
                        .lineLimit(2)
                        .accessibilityIdentifier("workout.music.playlist-name")
                    Text(viewModel.opensInSpotifyApp ? "Spotify 앱에서 열려요" : "\(linked.provider.displayName) · 이 루틴에 연결됨")
                        .font(GymupTypography.uiCaption)
                        .foregroundStyle(GymupColors.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                playButton
            }
            .padding(14)
            .background(GymupColors.surface, in: RoundedRectangle(cornerRadius: 16))

            if let message = viewModel.errorMessage {
                Text(message)
                    .font(GymupTypography.uiCaption)
                    .foregroundStyle(GymupColors.critical)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("workout.music.error")
            }
            Text("다른 플레이리스트는 루틴 상세의 '플레이리스트 연결'에서 바꿀 수 있어요.")
                .font(GymupTypography.uiCaption)
                .foregroundStyle(GymupColors.tertiaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var playButton: some View {
        Button {
            Task { await viewModel.togglePlayback() }
        } label: {
            ZStack {
                if viewModel.isLoading {
                    ProgressView().controlSize(.small).tint(.white)
                } else {
                    Image(systemName: playSymbol)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 48, height: 48)
            .background(GymupColors.accent, in: Circle())
            .contentShape(Circle())
        }
        .buttonStyle(.gymupPressable)
        .disabled(viewModel.isLoading)
        .accessibilityLabel(viewModel.opensInSpotifyApp ? "Spotify에서 열기" : viewModel.isPlaying ? "일시 정지" : "재생")
        .accessibilityIdentifier("workout.music.playback")
    }

    private var playSymbol: String {
        if viewModel.opensInSpotifyApp { return "arrow.up.right" }
        return viewModel.isPlaying ? "pause.fill" : "play.fill"
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("이 루틴에 연결된 플레이리스트가 없어요")
                .font(GymupTypography.uiStrong)
                .foregroundStyle(GymupColors.primaryText)
            Text("운동을 마친 뒤 루틴 상세의 '플레이리스트 연결'에서 Apple Music이나 Spotify 플레이리스트를 연결해 주세요.")
                .font(GymupTypography.uiCaption)
                .foregroundStyle(GymupColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GymupColors.surface, in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("workout.music.empty")
    }
}

#Preview {
    WorkoutMusicSheetView(linkedPlaylist: RoutinePlaylistReference(
        provider: .appleMusic, playlistId: "p1", playlistName: "하체 데이 플레이리스트", externalUrl: ""
    ))
    .preferredColorScheme(.dark)
}
