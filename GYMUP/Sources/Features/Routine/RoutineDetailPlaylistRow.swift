import SwiftUI

/// 루틴 상세의 플레이리스트 행. 연결된 플레이리스트가 있으면 운동 전에도 바로 틀 수 있는 재생 버튼을 보여 준다.
struct RoutineDetailPlaylistRow: View {
    let linked: RoutinePlaylistReference?
    let onPlaylist: () -> Void
    /// 연결된 플레이리스트의 재생 상태. 처음 누를 때 만든다.
    @State private var music: WorkoutMusicPlaybackViewModel?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                Button(action: onPlaylist) {
                    HStack(spacing: 12) {
                        Image("R2IconMusic").resizable().frame(width: 20, height: 20)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(linked?.playlistName ?? "플레이리스트 연결")
                                .font(GymupTypography.uiStrong)
                                .foregroundStyle(linked == nil ? GymupColors.secondaryText : GymupColors.primaryText)
                                .lineLimit(1)
                                .frame(minHeight: 21)
                            Text(linked.map { "\($0.provider.displayName) · 운동 중 바로 재생" } ?? "음악 서비스의 플레이리스트를 연결해요")
                                .font(GymupTypography.uiCaption)
                                .foregroundStyle(GymupColors.tertiaryText)
                                .frame(minHeight: 15)
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.gymupPressable)
                .accessibilityElement(children: .combine)
                .accessibilityHint(linked == nil ? "플레이리스트를 연결합니다" : "연결된 플레이리스트를 바꿉니다")
                .accessibilityIdentifier("routine.detail.playlist")

                if let linked {
                    playButton(linked)
                }
                Button(action: onPlaylist) {
                    Image("H3IconChevronRight").resizable().frame(width: 18, height: 18)
                        .frame(width: 28, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.gymupPressable)
                .accessibilityHidden(true)
            }
            .padding(.vertical, 8)
            .overlay(alignment: .bottom) {
                Rectangle().fill(GymupColors.border).frame(height: 1)
            }

            if let message = music?.errorMessage {
                Text(message)
                    .font(GymupTypography.uiCaption)
                    .foregroundStyle(GymupColors.critical)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("routine.detail.playlist.error")
            }
        }
    }

    private func playButton(_ linked: RoutinePlaylistReference) -> some View {
        let isCurrent = music?.linkedPlaylist?.playlistId == linked.playlistId
        let isPlaying = isCurrent && music?.isPlaying == true
        let isLoading = isCurrent && music?.isLoading == true
        return Button {
            Task { await toggle(linked) }
        } label: {
            ZStack {
                if isLoading {
                    ProgressView().controlSize(.small).tint(.white)
                } else {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 36, height: 36)
            .background(GymupColors.accent, in: Circle())
            .frame(width: 44, height: 44)
            .contentShape(Circle())
        }
        .buttonStyle(.gymupPressable)
        .disabled(isLoading)
        .accessibilityLabel(isPlaying ? "플레이리스트 일시 정지" : "플레이리스트 재생")
        .accessibilityIdentifier("routine.detail.playlist.play")
    }

    /// 연결이 바뀌었으면 새 재생 상태를 만든 뒤, 재생 중이면 멈추고 아니면 재생한다.
    private func toggle(_ linked: RoutinePlaylistReference) async {
        if music?.linkedPlaylist != linked {
            music = WorkoutMusicPlaybackViewModel(linkedPlaylist: linked)
        }
        await music?.togglePlayback()
    }
}
