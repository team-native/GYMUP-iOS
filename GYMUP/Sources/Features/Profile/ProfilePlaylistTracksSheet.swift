import Observation
import SwiftUI

/// 루틴에 연결된 플레이리스트의 곡 목록을 불러오는 상태.
@Observable
@MainActor
final class PlaylistTracksViewModel {
    enum State: Equatable {
        case loading
        case loaded([PlaylistTrackPreview])
        case failed(String)
    }

    let reference: RoutinePlaylistReference
    private(set) var state: State = .loading
    private let loadTracks: (RoutinePlaylistReference) async throws -> [PlaylistTrackPreview]

    init(
        reference: RoutinePlaylistReference,
        loadTracks: @escaping (RoutinePlaylistReference) async throws -> [PlaylistTrackPreview] = PlaylistTrackLoader.tracks
    ) {
        self.reference = reference
        self.loadTracks = loadTracks
    }

    func load() async {
        state = .loading
        do {
            state = .loaded(try await loadTracks(reference))
        } catch {
            let message = (error as? LocalizedError)?.errorDescription
            state = .failed(message ?? "곡 목록을 불러오지 못했어요. 잠시 후 다시 시도해 주세요.")
        }
    }

    /// "12곡 · 42분"처럼 곡 수와 전체 길이를 요약한다.
    var summaryText: String? {
        guard case let .loaded(tracks) = state, !tracks.isEmpty else { return nil }
        let totalMinutes = tracks.compactMap(\.durationSeconds).reduce(0, +) / 60
        guard totalMinutes > 0 else { return "\(tracks.count)곡" }
        let duration = totalMinutes >= 60
            ? "\(totalMinutes / 60)시간 \(totalMinutes % 60)분"
            : "\(totalMinutes)분"
        return "\(tracks.count)곡 · \(duration)"
    }
}

/// 마이 > 플레이리스트에서 루틴 줄을 누르면 뜨는 곡 목록.
struct ProfilePlaylistTracksSheet: View {
    let routineTitle: String
    @State private var viewModel: PlaylistTracksViewModel

    init(routineTitle: String, viewModel: PlaylistTracksViewModel) {
        self.routineTitle = routineTitle
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: GymupSpacing.medium) {
            header
            content
        }
        .padding(.horizontal, GymupSpacing.large)
        .padding(.top, GymupSpacing.xLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(GymupColors.canvas)
        .task { await viewModel.load() }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: GymupSpacing.medium) {
            VStack(alignment: .leading, spacing: GymupSpacing.xSmall) {
                Text(routineTitle)
                    .font(ProfileTypography.pageTitle)
                    .foregroundStyle(GymupColors.primaryText)
                Text("\(viewModel.reference.provider.displayName) · \(viewModel.reference.playlistName)")
                    .font(ProfileTypography.caption)
                    .foregroundStyle(GymupColors.secondaryText)
                    .lineLimit(2)
                if let summary = viewModel.summaryText {
                    Text(summary)
                        .font(ProfileTypography.caption)
                        .foregroundStyle(GymupColors.brandText)
                        .accessibilityIdentifier("playlist.tracks.summary")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let url = URL(string: viewModel.reference.externalUrl), url.scheme == "https" {
                Link(destination: url) {
                    Text("앱에서 열기")
                        .font(ProfileTypography.caption)
                        .foregroundStyle(GymupColors.primaryText)
                        .padding(.horizontal, GymupSpacing.medium)
                        .frame(minHeight: 36)
                        .overlay { Capsule().strokeBorder(GymupColors.border, lineWidth: 1) }
                }
                .accessibilityLabel("\(viewModel.reference.provider.displayName)에서 플레이리스트 열기")
                .accessibilityIdentifier("playlist.tracks.open")
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .loading:
            ProgressView()
                .tint(GymupColors.primaryText)
                .frame(maxWidth: .infinity, minHeight: 160)
                .accessibilityLabel("곡 목록을 불러오는 중")
        case let .failed(message):
            VStack(spacing: GymupSpacing.medium) {
                Text(message)
                    .font(ProfileTypography.caption)
                    .foregroundStyle(GymupColors.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Button("다시 시도") { Task { await viewModel.load() } }
                    .font(ProfileTypography.action)
                    .foregroundStyle(GymupColors.primaryText)
                    .padding(.horizontal, GymupSpacing.large)
                    .frame(minHeight: 44)
                    .overlay { Capsule().strokeBorder(GymupColors.border, lineWidth: 1) }
                    .buttonStyle(.gymupPressable)
                    .accessibilityIdentifier("playlist.tracks.retry")
                if viewModel.reference.provider == .spotify {
                    Button("Spotify 앱에서 곡 보기") {
                        Task { await SpotifyPlaylistLink.open(playlistID: viewModel.reference.playlistId) }
                    }
                    .font(ProfileTypography.action)
                    .foregroundStyle(GymupColors.brandText)
                    .frame(minHeight: 44)
                    .buttonStyle(.gymupPressable)
                    .accessibilityIdentifier("playlist.tracks.open-spotify")
                }
            }
            .frame(maxWidth: .infinity, minHeight: 160)
        case let .loaded(tracks) where tracks.isEmpty:
            GymupEmptyState(
                symbol: "music.note.list",
                title: "곡이 없어요",
                message: "이 플레이리스트에 곡을 추가하면 여기에 보여요."
            )
        case let .loaded(tracks):
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 0) {
                    ForEach(Array(tracks.enumerated()), id: \.offset) { index, track in
                        PlaylistTrackRow(index: index + 1, track: track)
                    }
                }
                .padding(.bottom, GymupSpacing.xxLarge)
            }
            .accessibilityIdentifier("playlist.tracks.list")
        }
    }
}

private struct PlaylistTrackRow: View {
    let index: Int
    let track: PlaylistTrackPreview

    var body: some View {
        HStack(spacing: GymupSpacing.medium) {
            artwork

            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(ProfileTypography.rowTitle)
                    .foregroundStyle(GymupColors.primaryText)
                    .lineLimit(1)
                if !track.artist.isEmpty {
                    Text(track.artist)
                        .font(ProfileTypography.caption)
                        .foregroundStyle(GymupColors.secondaryText)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let duration = track.durationText {
                Text(duration)
                    .font(ProfileTypography.caption)
                    .foregroundStyle(GymupColors.secondaryText)
                    .monospacedDigit()
            }
        }
        .padding(.vertical, GymupSpacing.small)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var artwork: some View {
        AsyncImage(url: track.artworkURL) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            Image(systemName: "music.note")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(GymupColors.secondaryText)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(GymupColors.surface)
        }
        .frame(width: 44, height: 44)
        .clipShape(RoundedRectangle(cornerRadius: GymupRadius.small))
    }

    private var accessibilityText: String {
        var parts = ["\(index)번째 곡", track.title]
        if !track.artist.isEmpty { parts.append(track.artist) }
        if let duration = track.durationText { parts.append(duration) }
        return parts.joined(separator: ", ")
    }
}

/// 곡 목록 시트를 띄울 때 넘기는 값.
struct PlaylistTracksPresentation: Identifiable {
    let routineTitle: String
    let reference: RoutinePlaylistReference

    var id: String { "\(reference.provider.rawValue):\(reference.playlistId):\(routineTitle)" }
}
