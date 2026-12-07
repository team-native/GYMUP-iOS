import XCTest
@testable import GYMUP

final class GoalStoreTests: XCTestCase {
    /// 이 기기에서 온보딩을 하지 않은 계정도 마이 화면에서 목표를 만들면 바로 진행 중 목표가 생겨야 한다.
    @MainActor
    func testStartingGoalWithoutLocalOnboardingCreatesActiveGoal() throws {
        let suite = "gymup.goalstore.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = GoalStore(defaults: defaults)
        XCTAssertNil(store.settings)

        let goal = ProfileGoalRecord(type: .strength, workoutsPerWeek: 4, durationWeeks: 8,
                                     period: "진행 중", growth: 0, completedWeeks: 0, isCurrent: true)
        store.start(goal, historyStore: HistoryStore())

        let settings = try XCTUnwrap(store.settings)
        XCTAssertEqual(settings.goal, 1)
        XCTAssertEqual(settings.frequency, 4)
        XCTAssertEqual(settings.weeks, 8)
        XCTAssertEqual(settings.purposes, ["근력 향상"])
    }

    /// 온보딩에서 고른 운동 목적은 새 목표를 만들어도 덮어쓰지 않는다.
    @MainActor
    func testStartingGoalKeepsExistingOnboardingPurposes() throws {
        let suite = "gymup.goalstore.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: "onboarding.completed")
        defaults.set(2, forKey: "onboarding.experience")
        defaults.set("근비대,자세 교정", forKey: "onboarding.purposes")
        let store = GoalStore(defaults: defaults)

        let goal = ProfileGoalRecord(type: .body, workoutsPerWeek: 3, durationWeeks: 12,
                                     period: "진행 중", growth: 0, completedWeeks: 0, isCurrent: true)
        store.start(goal, historyStore: HistoryStore())

        let settings = try XCTUnwrap(store.settings)
        XCTAssertEqual(settings.experience, 2)
        XCTAssertEqual(settings.purposes, ["근비대", "자세 교정"])
    }
}
