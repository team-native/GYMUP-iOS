import SwiftUI

/// 마이 > 플레이리스트의 루틴 한 줄. 연결된 줄은 눌러서 곡 목록을 볼 수 있다.
struct RoutinePlaylistRow: View {
    let routine: RoutinePlan
    let reference: RoutinePlaylistReference?
    let isPreparing: Bool
    let isDisabled: Bool
    /// 플레이리스트가 연결된 줄만 값이 있다. 누르면 곡 목록 시트를 연다.
    let onShowTracks: (() -> Void)?
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: GymupSpacing.small) {
                    summary
                    actionButton.frame(maxWidth: .infinity, alignment: .trailing)
                }
            } else {
                HStack(spacing: GymupSpacing.medium) {
                    summary
                    actionButton
                }
            }
        }
        .padding(.vertical, GymupSpacing.medium)
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
        .overlay(alignment: .bottom) {
            Rectangle().fill(GymupColors.separator).frame(height: 1)
        }
    }

    /// 아이콘과 이름 영역. 연결된 줄이면 눌러서 곡 목록을 볼 수 있다.
    @ViewBuilder
    private var summary: some View {
        if let onShowTracks {
            Button(action: onShowTracks) {
                HStack(spacing: GymupSpacing.medium) {
                    icon
                    details
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.gymupPressable)
            .accessibilityElement(children: .combine)
            .accessibilityHint("플레이리스트에 담긴 곡을 봅니다")
            .accessibilityIdentifier("playlist.routine.\(routine.id).tracks")
        } else {
            HStack(spacing: GymupSpacing.medium) {
                icon
                details
            }
        }
    }

    private var icon: some View {
        Image(systemName: "music.note")
            .font(.system(size: 16, weight: .medium))
            .foregroundStyle(reference == nil ? GymupColors.secondaryText : GymupColors.brandText)
            .frame(width: 40, height: 40)
            .background(
                reference == nil ? GymupColors.surface : GymupColors.accent.opacity(0.14),
                in: RoundedRectangle(cornerRadius: GymupRadius.small)
            )
            .accessibilityHidden(true)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: GymupSpacing.xSmall) {
            Text(routine.title)
                .font(ProfileTypography.rowTitle)
                .foregroundStyle(GymupColors.primaryText)
                .fixedSize(horizontal: false, vertical: true)
            Group {
                if let reference {
                    Text("\(reference.provider.displayName) · \(reference.playlistName)")
                        .foregroundStyle(GymupColors.secondaryText)
                    + Text(onShowTracks == nil ? "" : " · 곡 보기 ›")
                        .foregroundStyle(GymupColors.brandText)
                } else {
                    Text("연결 안 됨")
                        .foregroundStyle(GymupColors.secondaryText)
                }
            }
            .font(ProfileTypography.caption)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var actionButton: some View {
        Button(action: action) {
            HStack(spacing: GymupSpacing.xSmall) {
                if isPreparing { ProgressView().controlSize(.small) }
                Text(isPreparing ? "준비 중" : (reference == nil ? "연결" : "변경"))
                    .font(ProfileTypography.caption)
            }
            .foregroundStyle(GymupColors.primaryText)
            .padding(.horizontal, GymupSpacing.large)
            .frame(minWidth: 56, minHeight: 44)
            .overlay { Capsule().strokeBorder(GymupColors.border, lineWidth: 1) }
            .contentShape(Capsule())
        }
        .buttonStyle(.gymupPressable)
        .disabled(isDisabled)
        .accessibilityLabel("\(routine.title) 플레이리스트 \(reference == nil ? "연결" : "변경")")
        .accessibilityHint("선택한 음악 서비스의 플레이리스트를 연결합니다")
        .accessibilityIdentifier("playlist.routine.\(routine.id).edit")
    }
}
