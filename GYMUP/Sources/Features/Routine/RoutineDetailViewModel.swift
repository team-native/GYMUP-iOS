import Observation

@Observable
@MainActor
final class RoutineDetailViewModel {
    let store: RoutineStore
    let routineID: String
    var isMoreActionsPresented = false
    var isDeleteConfirmationPresented = false

    private let playlistReader: RoutinePlaylistReading?

    init(store: RoutineStore, routineID: String, playlistReader: RoutinePlaylistReading? = nil) {
        self.store = store
        self.routineID = routineID
        self.playlistReader = playlistReader
    }

    var routine: RoutinePlan? { store.routine(id: routineID) }

    /// 서버에 저장된 플레이리스트 연결로 로컬 값을 맞춘다.
    func refreshPlaylist() async {
        guard let playlistReader else { return }
        await store.refreshPlaylist(for: routineID, using: playlistReader)
    }

    func presentMoreActions() {
        isMoreActionsPresented = true
    }

    func duplicateRoutine() -> String? {
        store.duplicateRoutine(id: routineID)
    }

    func presentDeleteConfirmation() {
        isDeleteConfirmationPresented = true
    }

    func cancelDeleteConfirmation() {
        isDeleteConfirmationPresented = false
    }

    @discardableResult
    func confirmDeleteRoutine() -> Bool {
        guard store.deleteRoutine(id: routineID) else { return false }
        isDeleteConfirmationPresented = false
        return true
    }

    var summary: String {
        guard let routine else { return "" }
        return "\(routine.title) · \(routine.displayedExerciseCount)종목 · 약 \(routine.durationMinutes)분 · \(routine.displayedSetCount)세트"
    }
}
