import SwiftUI

struct ProfilePlaylistView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable private var store: RoutineStore
    @State private var routineViewModel: RoutineViewModel
    @State private var selectedProvider: PlaylistProvider = .appleMusic
    @State private var selectionPresentation: PlaylistTrackSelectionPresentation?
    @State private var saveErrorMessage: String?
    @State private var tracksPresentation: PlaylistTracksPresentation?

    private let routineService: RoutineAPIService?
    private let focusedRoutineID: String?

    /// `focusedRoutineID`를 주면 그 루틴만 보여 준다(루틴 상세에서 들어올 때).
    @MainActor
    init(store: RoutineStore, routineService: RoutineAPIService?, focusedRoutineID: String? = nil) {
        self.store = store
        _routineViewModel = State(initialValue: RoutineViewModel(store: store, routineCreator: routineService))
        self.routineService = routineService
        self.focusedRoutineID = focusedRoutineID
        let linkedProvider = focusedRoutineID.flatMap { store.routine(id: $0)?.linkedPlaylist?.provider }
            ?? store.routines.lazy.compactMap(\.linkedPlaylist).first?.provider
        _selectedProvider = State(initialValue: linkedProvider ?? .appleMusic)
    }

    private var routines: [RoutinePlan] {
        store.routines.filter { !$0.isEmpty && (focusedRoutineID == nil || $0.id == focusedRoutineID) }
    }

    var body: some View {
        VStack(spacing: 0) {
            GymupDetailNavigationBar(title: "플레이리스트", onBack: dismiss.callAsFunction)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: GymupSpacing.large) {
                    providerPicker

                    if let saveErrorMessage {
                        Text(saveErrorMessage)
                            .font(GymupTypography.caption)
                            .foregroundStyle(GymupColors.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if routines.isEmpty {
                        GymupEmptyState(
                            symbol: "music.note.list",
                            title: "연결할 루틴이 없어요",
                            message: "운동 루틴을 만든 뒤 플레이리스트를 연결할 수 있어요."
                        )
                    } else {
                        VStack(spacing: 0) {
                            ForEach(routines) { routine in
                                let reference = store.playlistReference(for: routine.id, provider: selectedProvider)
                                // 탭과 다른 서비스로 연결돼 있어도 "연결 안 됨"으로 보이지 않게, 실제 연결을 보여 준다.
                                RoutinePlaylistRow(
                                    routine: routine,
                                    reference: routine.linkedPlaylist,
                                    isPreparing: routineViewModel.preparingServerRoutineID == routine.id,
                                    isDisabled: routineViewModel.isPreparingServerRoutineID,
                                    onShowTracks: routine.linkedPlaylist.map { linked in
                                        { tracksPresentation = PlaylistTracksPresentation(routineTitle: routine.title, reference: linked) }
                                    }
                                ) {
                                    saveErrorMessage = nil
                                    selectionPresentation = PlaylistTrackSelectionPresentation(
                                        routineID: routine.id,
                                        routineTitle: routine.title,
                                        provider: selectedProvider,
                                        currentPlaylist: reference
                                    )
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, GymupSpacing.large)
                .padding(.top, GymupSpacing.small)
                .padding(.bottom, GymupSpacing.xxLarge)
            }
        }
        .background(GymupColors.canvas.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { await refreshPlaylistsFromServer() }
        .sheet(item: $selectionPresentation) { presentation in
            ProfilePlaylistTrackSelectionView(presentation: presentation) { item in
                try await savePlaylist(item, for: presentation.routineID)
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(GymupColors.canvas)
        }
        .sheet(item: $tracksPresentation) { presentation in
            ProfilePlaylistTracksSheet(
                routineTitle: presentation.routineTitle,
                viewModel: PlaylistTracksViewModel(reference: presentation.reference)
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationBackground(GymupColors.canvas)
        }
    }

    private var providerPicker: some View {
        HStack(spacing: GymupSpacing.xSmall) {
            ForEach(PlaylistProvider.allCases) { provider in
                Button {
                    selectedProvider = provider
                    saveErrorMessage = nil
                } label: {
                    Text(provider.displayName)
                        .font(ProfileTypography.caption)
                        .foregroundStyle(
                            selectedProvider == provider ? GymupColors.primaryText : GymupColors.secondaryText
                        )
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background {
                            if selectedProvider == provider {
                                RoundedRectangle(cornerRadius: GymupRadius.small)
                                    .fill(GymupColors.elevatedSurface)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.gymupPressable)
                .accessibilityLabel("\(provider.displayName) 선택")
                .accessibilityValue(selectedProvider == provider ? "선택됨" : "선택 안 됨")
                .accessibilityAddTraits(selectedProvider == provider ? .isSelected : [])
                .accessibilityIdentifier("playlist.provider.\(provider == .appleMusic ? "appleMusic" : "spotify")")
            }
        }
        .padding(GymupSpacing.xSmall)
        .background(GymupColors.surface, in: RoundedRectangle(cornerRadius: GymupRadius.medium))
    }

    @MainActor
    private func refreshPlaylistsFromServer() async {
        guard let routineService else { return }
        for routine in routines where routine.serverRoutineId != nil {
            await store.refreshPlaylist(for: routine.id, using: routineService)
        }
    }

    @MainActor
    private func savePlaylist(_ item: PlaylistCatalogItem, for localRoutineID: String) async throws {
        guard let routineService else {
            throw PlaylistProviderError.notConfigured("지금은 플레이리스트를 저장할 수 없어요.")
        }
        guard let routine = store.routine(id: localRoutineID), !routine.isEmpty else {
            throw PlaylistProviderError.playlistLoadFailed("루틴을 찾을 수 없어요. 다시 선택해 주세요.")
        }

        if routine.serverRoutineId == nil {
            switch await routineViewModel.prepareServerRoutineID(for: localRoutineID) {
            case .ready:
                break
            case let .failed(message):
                throw PlaylistProviderError.playlistLoadFailed(message)
            }
        }

        guard let serverRoutineID = store.routine(id: localRoutineID)?.serverRoutineId,
              !serverRoutineID.isEmpty else {
            throw PlaylistProviderError.notConfigured("루틴을 먼저 저장해야 플레이리스트를 연결할 수 있어요.")
        }

        let response = try await routineService.updatePlaylist(
            routineId: serverRoutineID,
            request: UpdateRoutinePlaylistRequest(
                provider: item.provider.rawValue,
                playlistId: item.playlistId,
                playlistName: item.name,
                externalUrl: item.externalUrl
            )
        )
        guard response.routineId == serverRoutineID,
              response.playlist.provider == item.provider.rawValue,
              response.playlist.playlistId == item.playlistId,
              !response.playlist.playlistName.isEmpty,
              URL(string: response.playlist.externalUrl)?.scheme == "https" else {
            throw APIClientError.invalidResponse
        }

        let reference = RoutinePlaylistReference(
            provider: item.provider,
            playlistId: response.playlist.playlistId,
            playlistName: response.playlist.playlistName,
            externalUrl: response.playlist.externalUrl
        )
        guard store.storePlaylistReference(reference, for: localRoutineID) else {
            throw APIClientError.invalidResponse
        }
    }
}

#Preview {
    NavigationStack {
        ProfilePlaylistView(store: RoutineStore(), routineService: nil)
    }
    .preferredColorScheme(.dark)
}
