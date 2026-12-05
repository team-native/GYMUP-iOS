import SwiftUI

struct RoutineDetailView: View {
    let onEdit: () -> Void
    let onDuplicate: (String) -> Void
    let onDelete: () -> Void
    let onStart: () -> Void
    let onPlaylist: () -> Void
    let isStarting: Bool
    let isStartDisabled: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: RoutineDetailViewModel

    init(store: RoutineStore, routineID: String, playlistReader: RoutinePlaylistReading? = nil,
         onEdit: @escaping () -> Void, onDuplicate: @escaping (String) -> Void, onDelete: @escaping () -> Void,
         onStart: @escaping () -> Void, onPlaylist: @escaping () -> Void = {},
         isStarting: Bool = false, isStartDisabled: Bool = false) {
        _viewModel = State(initialValue: RoutineDetailViewModel(
            store: store, routineID: routineID, playlistReader: playlistReader
        ))
        self.onEdit = onEdit
        self.onDuplicate = onDuplicate
        self.onDelete = onDelete
        self.onStart = onStart
        self.onPlaylist = onPlaylist
        self.isStarting = isStarting
        self.isStartDisabled = isStartDisabled
    }

    var body: some View {
        ZStack(alignment: .top) {
            GymupColors.canvas.ignoresSafeArea()
            if let routine = viewModel.routine {
                heroBackground(routine.coverAssetName)
            }
            VStack(spacing: 0) {
                navigationBar
                if let routine = viewModel.routine {
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 4) {
                            heroSummary(routine)
                                .padding(.top, 56)
                                .padding(.bottom, 30)
                            muscleGroups(routine)
                                .padding(.bottom, 8)
                            ForEach(routine.exercises) { exercise in
                                RoutineExerciseRow(exercise: exercise)
                            }
                            playlist(routine.linkedPlaylist)
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 24)
                    }
                } else {
                    GymupEmptyState(symbol: "dumbbell", title: "루틴을 찾을 수 없어요", message: "목록으로 돌아가 루틴을 선택해 주세요.")
                        .frame(maxHeight: .infinity)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task { await viewModel.refreshPlaylist() }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if viewModel.routine != nil { actions }
        }
        .overlay { moreActionsOverlay }
        .overlay { deleteConfirmationOverlay }
    }

    private var navigationBar: some View {
        HStack {
            Button(action: dismiss.callAsFunction) {
                Image("GymupIconChevronLeft").resizable().frame(width: 24, height: 24)
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("뒤로")
            Spacer()
            Button(action: viewModel.presentMoreActions) {
                Image("R2IconMore").resizable().frame(width: 22, height: 22)
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("루틴 더보기")
            .accessibilityIdentifier("routine.detail.more")
        }
        .buttonStyle(.gymupPressable)
        .padding(.horizontal, 8)
        .frame(height: 48)
    }

    private func heroBackground(_ assetName: String) -> some View {
        GeometryReader { geometry in
            Image(assetName)
                .resizable()
                .scaledToFill()
                .frame(width: geometry.size.width, height: 206 + geometry.safeAreaInsets.top)
                .clipped()
                .overlay {
                    LinearGradient(stops: [
                        .init(color: GymupColors.canvas.opacity(0.3), location: 0.2),
                        .init(color: GymupColors.canvas, location: 1)
                    ], startPoint: .top, endPoint: .bottom)
                }
                .offset(y: -geometry.safeAreaInsets.top)
        }
        .allowsHitTesting(false)
    }

    private func heroSummary(_ routine: RoutinePlan) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(routine.name)
                .font(GymupTypography.routineTitle)
                .tracking(-0.28)
                .foregroundStyle(GymupColors.primaryText)
                .frame(height: 36)
            Text(viewModel.summary)
                .font(GymupTypography.uiMedium)
                .foregroundStyle(GymupColors.secondaryText)
                .frame(minHeight: 19)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    private func muscleGroups(_ routine: RoutinePlan) -> some View {
        HStack(spacing: 8) {
            ForEach(routine.muscleGroups, id: \.self) { group in
                Text(group)
                    .font(GymupTypography.uiCaption)
                    .foregroundStyle(GymupColors.secondaryText)
                    .frame(height: 15)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(GymupColors.elevatedSurface, in: Capsule())
            }
        }
    }

    private func playlist(_ linked: RoutinePlaylistReference?) -> some View {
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
                Image("H3IconChevronRight").resizable().frame(width: 18, height: 18)
            }
            .padding(.vertical, 14)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) {
                Rectangle().fill(GymupColors.border).frame(height: 1)
            }
        }
        .buttonStyle(.gymupPressable)
        .accessibilityElement(children: .combine)
        .accessibilityHint(linked == nil ? "플레이리스트를 연결합니다" : "연결된 플레이리스트를 바꿉니다")
        .accessibilityIdentifier("routine.detail.playlist")
    }

    private var actions: some View {
        HStack(spacing: 10) {
            GymupButton(title: "편집", variant: .elevated, font: GymupTypography.sectionTitle,
                        height: 50, cornerRadius: 999, action: onEdit)
                .frame(width: 80)
            GymupButton(title: isStarting ? "서버 저장 중…" : "운동 시작", isEnabled: !isStartDisabled,
                        font: GymupTypography.sectionTitle,
                        height: 50, cornerRadius: 999, action: onStart)
        }
        .padding(.horizontal, 36)
        .background(GymupColors.canvas)
    }

    @ViewBuilder
    private var moreActionsOverlay: some View {
        if viewModel.isMoreActionsPresented, let routine = viewModel.routine {
            GeometryReader { geometry in
                ZStack(alignment: .bottom) {
                    Color.black.opacity(0.6)
                        .ignoresSafeArea()
                        .onTapGesture { viewModel.isMoreActionsPresented = false }
                    RoutineMoreActionsSheet(
                        routineTitle: routine.title,
                        onEdit: {
                            viewModel.isMoreActionsPresented = false
                            onEdit()
                        },
                        onDuplicate: {
                            guard let duplicateID = viewModel.duplicateRoutine() else { return }
                            viewModel.isMoreActionsPresented = false
                            onDuplicate(duplicateID)
                        },
                        onDelete: {
                            viewModel.isMoreActionsPresented = false
                            viewModel.presentDeleteConfirmation()
                        },
                        onCancel: { viewModel.isMoreActionsPresented = false }
                    )
                    .padding(.horizontal, 8)
                    .padding(.bottom, geometry.safeAreaInsets.bottom)
                    .transition(.gymupBottomSheet)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(GymupMotion.standard, value: viewModel.isMoreActionsPresented)
            }
            .ignoresSafeArea()
        }
    }

    @ViewBuilder
    private var deleteConfirmationOverlay: some View {
        if viewModel.isDeleteConfirmationPresented, let routine = viewModel.routine {
            ZStack {
                Color.black.opacity(0.7)
                    .ignoresSafeArea()
                RoutineDeleteConfirmationDialog(
                    routineTitle: routine.title,
                    onCancel: { viewModel.cancelDeleteConfirmation() },
                    onDelete: {
                        guard viewModel.confirmDeleteRoutine() else { return }
                        onDelete()
                    }
                )
                .frame(width: 270)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()
            .transition(.opacity)
            .animation(GymupMotion.standard, value: viewModel.isDeleteConfirmationPresented)
        }
    }
}
