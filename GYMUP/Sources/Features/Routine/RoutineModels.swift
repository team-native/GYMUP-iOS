import Foundation
import Observation

struct RoutinePlaylistReference: Codable, Equatable, Hashable {
    let provider: PlaylistProvider
    let playlistId: String
    let playlistName: String
    let externalUrl: String
}

extension RoutinePlaylistReference {
    /// 서버 응답을 앱 모델로 바꾼다. 모르는 서비스이거나 값이 비어 있으면 nil.
    init?(response: RoutinePlaylistResponse) {
        guard let provider = PlaylistProvider(rawValue: response.provider),
              !response.playlistId.isEmpty,
              !response.playlistName.isEmpty,
              URL(string: response.externalUrl)?.scheme == "https" else { return nil }
        self.init(
            provider: provider,
            playlistId: response.playlistId,
            playlistName: response.playlistName,
            externalUrl: response.externalUrl
        )
    }
}

struct RoutinePlan: Identifiable, Hashable, Codable {
    let id: String
    var name: String
    var title: String
    var exerciseCount: Int
    let durationMinutes: Int
    let lastPerformed: String
    let coverAssetName: String
    let isRecommended: Bool
    var serverRoutineId: String?
    var playlistReferences: [String: RoutinePlaylistReference]?

    var exercises: [RoutineExercise] = []
    var muscleGroups: [String] = []
    var summarySetCount: Int?
    var totalPlannedSets: Int { exercises.reduce(0) { $0 + $1.setCount } }
    /// 운동 목록이 있으면 목록에서 센 값을 믿는다. 예전에 저장된 요약 숫자가 실제 목록과 어긋나 "6종목인데 5개" 같은 표시가 나왔다.
    var displayedSetCount: Int { exercises.isEmpty ? (summarySetCount ?? 0) : totalPlannedSets }
    var displayedExerciseCount: Int { exercises.isEmpty ? exerciseCount : exercises.count }

    var isEmpty: Bool { displayedExerciseCount == 0 }

    /// 이 루틴에 연결된 플레이리스트. 서버가 루틴당 하나만 두므로 하나만 돌려준다.
    /// 예전 데이터에 서비스별로 여러 개가 남아 있으면 `PlaylistProvider.allCases` 순서로 고른다.
    var linkedPlaylist: RoutinePlaylistReference? {
        guard let playlistReferences else { return nil }
        return PlaylistProvider.allCases.lazy.compactMap { playlistReferences[$0.rawValue] }.first
    }
    var summary: String { "\(title) · \(displayedExerciseCount)종목 · 약 \(durationMinutes)분 · \(lastPerformed)" }

    static let samples: [RoutinePlan] = {
        var plans = [
        RoutinePlan(id: "upper-a", name: "UPPER A", title: "상체 A", exerciseCount: 5,
                    durationMinutes: 55, lastPerformed: "3일 전", coverAssetName: "R1RoutineUpper", isRecommended: true),
        RoutinePlan(id: "lower-b", name: "LOWER B", title: "하체 B", exerciseCount: 5,
                    durationMinutes: 60, lastPerformed: "5일 전", coverAssetName: "R1RoutineLower", isRecommended: false),
        RoutinePlan(id: "back-c", name: "BACK C", title: "등 · 이두 C", exerciseCount: 6,
                    durationMinutes: 50, lastPerformed: "1주 전", coverAssetName: "R1RoutineBack", isRecommended: false)
        ]
        for index in plans.indices {
            switch plans[index].id {
            case "upper-a":
                plans[index].exercises = RoutineExercise.upper
                plans[index].muscleGroups = ["가슴", "어깨", "삼두"]
            case "lower-b":
                plans[index].exercises = RoutineExercise.lower
                plans[index].muscleGroups = ["하체", "코어"]
            case "back-c":
                plans[index].exercises = RoutineExercise.back
                plans[index].muscleGroups = ["등", "이두"]
            default: break
            }
        }
        return plans
    }()
}

@Observable
@MainActor
final class RoutineStore {
    var routines: [RoutinePlan] {
        didSet { persist() }
    }
    private let defaults: UserDefaults?
    private let storageKey = "routine.plans.v1"

    init(defaults: UserDefaults? = nil) {
        self.defaults = defaults
        let stored = defaults?.data(forKey: storageKey)
            .flatMap { try? JSONDecoder().decode([RoutinePlan].self, from: $0) }
        routines = stored.map { Self.usingExercisePhotos(in: Self.removingLegacyEmptySample(from: $0)) }
            ?? RoutinePlan.samples
    }

    /// 예전에 저장한 루틴은 부위별 공용 사진을 갖고 있다. 카탈로그에 있는 운동이면 그 운동의 사진으로 바꾼다.
    static func usingExercisePhotos(in routines: [RoutinePlan]) -> [RoutinePlan] {
        routines.map { routine in
            var routine = routine
            routine.exercises = routine.exercises.map { exercise in
                guard let entry = ExerciseCatalog.entry(for: exercise.id),
                      exercise.imageAssetName != entry.imageAssetName else { return exercise }
                return RoutineExercise(id: exercise.id, name: exercise.name, imageAssetName: entry.imageAssetName,
                                       setCount: exercise.setCount, repetitions: exercise.repetitions,
                                       weight: exercise.weight, restSeconds: exercise.restSeconds,
                                       measure: exercise.measure)
            }
            return routine
        }
    }

    /// 예전 버전이 샘플로 넣어 둔 운동 없는 '빈 루틴'(id: empty)을 지운다. 사용자가 만든 빈 루틴은 남긴다.
    static func removingLegacyEmptySample(from routines: [RoutinePlan]) -> [RoutinePlan] {
        routines.filter { !($0.id == "empty" && $0.isEmpty) }
    }

    private func persist() {
        guard let defaults, let data = try? JSONEncoder().encode(routines) else { return }
        defaults.set(data, forKey: storageKey)
    }

    func routine(id: String) -> RoutinePlan? { routines.first { $0.id == id } }

    @discardableResult
    func storeServerRoutineID(_ serverRoutineId: String, for localRoutineID: String) -> Bool {
        guard let index = routines.firstIndex(where: { $0.id == localRoutineID }) else { return false }
        routines[index].serverRoutineId = serverRoutineId
        return true
    }

    /// 연결한 플레이리스트를 저장한다. 서버처럼 루틴당 하나만 두므로 다른 서비스의 연결은 지운다.
    /// `nil`이면 연결을 해제한다.
    @discardableResult
    func storePlaylistReference(_ reference: RoutinePlaylistReference?, for localRoutineID: String) -> Bool {
        guard let index = routines.firstIndex(where: { $0.id == localRoutineID }) else { return false }
        routines[index].playlistReferences = reference.map { [$0.provider.rawValue: $0] }
        return true
    }

    /// 서버에 저장된 연결 정보로 로컬 값을 맞춘다. 서버에 루틴이 없거나 요청이 실패하면 로컬 값을 그대로 둔다.
    func refreshPlaylist(for localRoutineID: String, using reader: RoutinePlaylistReading) async {
        guard let serverRoutineID = routine(id: localRoutineID)?.serverRoutineId, !serverRoutineID.isEmpty,
              let response = try? await reader.playlist(routineId: serverRoutineID),
              response.routineId == serverRoutineID else { return }
        guard let playlist = response.playlist else {
            storePlaylistReference(nil, for: localRoutineID)
            return
        }
        guard let reference = RoutinePlaylistReference(response: playlist) else { return }
        storePlaylistReference(reference, for: localRoutineID)
    }

    func playlistReference(for localRoutineID: String, provider: PlaylistProvider) -> RoutinePlaylistReference? {
        routines.first(where: { $0.id == localRoutineID })?.playlistReferences?[provider.rawValue]
    }

    @discardableResult
    func duplicateRoutine(id: String) -> String? {
        guard let originalIndex = routines.firstIndex(where: { $0.id == id }) else { return nil }
        let original = routines[originalIndex]
        let duplicateTitle = nextDuplicateTitle(for: original.title)
        let duplicateID = UUID().uuidString.lowercased()
        let duplicate = RoutinePlan(
            id: duplicateID,
            name: duplicateTitle.uppercased(),
            title: duplicateTitle,
            exerciseCount: original.exerciseCount,
            durationMinutes: original.durationMinutes,
            lastPerformed: "기록 없음",
            coverAssetName: original.coverAssetName,
            isRecommended: false,
            exercises: original.exercises,
            muscleGroups: original.muscleGroups,
            summarySetCount: original.summarySetCount
        )
        routines.insert(duplicate, at: originalIndex + 1)
        return duplicateID
    }

    @discardableResult
    func deleteRoutine(id: String) -> Bool {
        guard let index = routines.firstIndex(where: { $0.id == id }) else { return false }
        routines.remove(at: index)
        return true
    }

    func saveRoutine(id: String?, title: String, exercises: [RoutineExercise]) -> String {
        let routineID = id ?? UUID().uuidString.lowercased()
        if let index = routines.firstIndex(where: { $0.id == routineID }) {
            routines[index].name = title.uppercased()
            routines[index].title = title
            routines[index].exerciseCount = exercises.count
            routines[index].exercises = exercises
            routines[index].summarySetCount = nil
            return routineID
        }

        routines.append(
            RoutinePlan(
                id: routineID,
                name: title.uppercased(),
                title: title,
                exerciseCount: exercises.count,
                durationMinutes: 0,
                lastPerformed: "",
                coverAssetName: "R1RoutineUpper",
                isRecommended: false,
                exercises: exercises
            )
        )
        return routineID
    }

    private func nextDuplicateTitle(for title: String) -> String {
        let baseTitle = "\(title) 복사본"
        let firstCandidate = String(baseTitle.prefix(20))
        guard routines.contains(where: { $0.title == firstCandidate }) else { return firstCandidate }

        var suffix = 2
        while true {
            let suffixTitle = " \(suffix)"
            let prefix = String(baseTitle.prefix(20 - suffixTitle.count))
            let candidate = prefix + suffixTitle
            if !routines.contains(where: { $0.title == candidate }) { return candidate }
            suffix += 1
        }
    }
}
