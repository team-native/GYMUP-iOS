import SwiftUI

enum RoutineRoute: Hashable {
    case detail(String)
    case create
    case edit(String)
    case editAndAddExercise(String)
    case emptyStart(String)
    case workout(String)
    case serverWorkout(String, serverWorkoutID: String, startedAt: Date)
    case playlist(String)

    var title: String {
        switch self {
        case .detail: "루틴 상세"
        case .create: "루틴 만들기"
        case .edit: "루틴 편집"
        case .editAndAddExercise: "루틴 편집"
        case .emptyStart: "빈 루틴"
        case .workout: "운동"
        case .serverWorkout: "운동"
        case .playlist: "플레이리스트"
        }
    }
}

struct RoutinePendingView: View {
    let route: RoutineRoute
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            GymupDetailNavigationBar(title: route.title, onBack: dismiss.callAsFunction)
            GymupEmptyState(symbol: "dumbbell", title: route.title, message: "이 화면은 준비 중이에요.")
                .frame(maxHeight: .infinity)
        }
        .background(GymupColors.canvas.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }
}
