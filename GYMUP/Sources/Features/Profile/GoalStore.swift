import Foundation
import Observation

@Observable
@MainActor
final class GoalStore {
    static let shared = GoalStore()
    private let defaults: UserDefaults
    private(set) var revision = 0
    private(set) var archived: [ProfileGoalRecord]
    private let activeGoalCompletedKey = "goals.active.completed.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        archived = defaults.data(forKey: "goals.archive.v1")
            .flatMap { try? JSONDecoder().decode([ProfileGoalRecord].self, from: $0) } ?? []
    }

    var settings: OnboardingStoredSettings? {
        _ = revision
        guard !defaults.bool(forKey: activeGoalCompletedKey) else { return nil }
        return OnboardingStoredSettings.load(from: defaults)
    }

    func goals(historyStore: HistoryStore) -> [ProfileGoalRecord] {
        guard !defaults.bool(forKey: activeGoalCompletedKey) else { return archived }
        guard let settings else { return archived }
        let growth = GrowthViewModel(historyStore: historyStore, goalSettings: settings)
        let current = ProfileGoalRecord(
            type: ProfileGoalType.allCases[settings.goal], workoutsPerWeek: settings.frequency,
            durationWeeks: settings.weeks, period: "진행 중", growth: growth.growth,
            completedWeeks: max(growth.currentWeek - 1, 0), isCurrent: true
        )
        return [current] + archived
    }

    func start(_ goal: ProfileGoalRecord, historyStore: HistoryStore, now: Date = .now) {
        if var previous = goals(historyStore: historyStore).first(where: \.isCurrent) {
            previous.isCurrent = false
            previous.period = settings?.goalStartedAt.map { HistoryDateText.string($0, format: "yyyy.MM.dd") } ?? "이전 목표"
            previous.period += " – " + HistoryDateText.string(now, format: "yyyy.MM.dd")
            archived.insert(previous, at: 0)
        }
        defaults.set(try? JSONEncoder().encode(archived), forKey: "goals.archive.v1")
        defaults.set(false, forKey: activeGoalCompletedKey)
        defaults.set(ProfileGoalType.allCases.firstIndex(of: goal.type) ?? 0, forKey: "onboarding.goal")
        defaults.set(goal.workoutsPerWeek, forKey: "onboarding.frequency")
        defaults.set(goal.durationWeeks, forKey: "onboarding.weeks")
        defaults.set(ISO8601DateFormatter().string(from: now), forKey: "onboarding.goal.startedAt")
        fillMissingOnboardingValues(for: goal.type)
        revision += 1
    }

    /// 이 기기에서 온보딩을 거치지 않은 계정(다른 기기에서 가입 등)은 운동 목적 값이 없어
    /// 목표를 만들어도 `settings`가 nil로 남는다. 비어 있는 값만 목표 유형에 맞는 기본값으로 채운다.
    private func fillMissingOnboardingValues(for type: ProfileGoalType) {
        let purposes = defaults.string(forKey: "onboarding.purposes") ?? ""
        if purposes.split(separator: ",").isEmpty {
            let defaultPurpose = switch type {
            case .body: "체지방 감량"
            case .strength: "근력 향상"
            case .consistency: "체력 · 건강"
            }
            defaults.set(defaultPurpose, forKey: "onboarding.purposes")
        }
        if !(0...3).contains(defaults.integer(forKey: "onboarding.experience")) {
            defaults.set(0, forKey: "onboarding.experience")
        }
        defaults.set(true, forKey: "onboarding.completed")
    }

    func completeActiveGoal(
        historyStore: HistoryStore,
        response: CompleteGoalResponse,
        now: Date = .now
    ) {
        guard response.status == "COMPLETED",
              var current = goals(historyStore: historyStore).first(where: \.isCurrent) else { return }
        current.isCurrent = false
        current.growth = 100
        current.badge = response.peakFormUnlocked ? "PEAK" : nil
        current.period = "완료 · \(HistoryDateText.string(Self.date(from: response.completedAt) ?? now, format: "yyyy.MM.dd"))"
        archived.insert(current, at: 0)
        defaults.set(try? JSONEncoder().encode(archived), forKey: "goals.archive.v1")
        defaults.set(true, forKey: activeGoalCompletedKey)
        revision += 1
    }

    private static func date(from value: String) -> Date? {
        let options: [ISO8601DateFormatter.Options] = [
            [.withInternetDateTime, .withFractionalSeconds],
            [.withInternetDateTime]
        ]
        for formatOptions in options {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = formatOptions
            if let date = formatter.date(from: value) { return date }
        }
        return nil
    }
}
