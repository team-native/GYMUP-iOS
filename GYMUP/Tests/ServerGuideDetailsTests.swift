import XCTest
@testable import GYMUP

final class ServerGuideDetailsTests: XCTestCase {
    /// 서버 가이드의 안전 안내·영상 출처를 받고, 예전 응답처럼 없을 때도 실패하지 않아야 한다.
    func testGuideDecodesSafetyNoticeAndAttributionWhenPresent() throws {
        let json = Data("""
        {"exerciseId":"bench","name":"벤치프레스","mediaUrl":"https://example.test/a.mp4","mediaType":"video/mp4",
         "targetMuscles":["가슴"],"keyPoints":["발을 고정"],"commonMistakes":["튕기기"],
         "safetyNotice":"통증이 있으면 중단하세요.","sources":["https://example.test"],
         "mediaAttribution":"MIT OpenCourseWare"}
        """.utf8)
        let guide = try JSONDecoder().decode(ExerciseGuideResponse.self, from: json)
        XCTAssertEqual(guide.safetyNotice, "통증이 있으면 중단하세요.")
        XCTAssertEqual(guide.mediaAttribution, "MIT OpenCourseWare")

        let old = Data("""
        {"exerciseId":"bench","mediaUrl":"","targetMuscles":[],"keyPoints":[],"commonMistakes":[]}
        """.utf8)
        let oldGuide = try JSONDecoder().decode(ExerciseGuideResponse.self, from: old)
        XCTAssertNil(oldGuide.safetyNotice)
        XCTAssertNil(oldGuide.mediaAttribution)
    }

    /// 영상이 없는 운동은 서버가 mediaUrl을 null로 주거나 빼도 나머지 가이드는 그대로 받아야 한다.
    func testGuideWithoutVideoStillDecodes() throws {
        for mediaField in [#""mediaUrl":null,"#, ""] {
            let json = Data("""
            {"exerciseId":"crunch",\(mediaField)"targetMuscles":["복근"],"keyPoints":["허리를 바닥에 붙입니다."],
             "commonMistakes":["목 당기기"],"safetyNotice":"통증이 있으면 중단하세요."}
            """.utf8)
            let guide = try JSONDecoder().decode(ExerciseGuideResponse.self, from: json)
            XCTAssertEqual(guide.mediaUrl, "")
            XCTAssertEqual(guide.keyPoints, ["허리를 바닥에 붙입니다."])
            XCTAssertEqual(guide.safetyNotice, "통증이 있으면 중단하세요.")
        }
    }

    /// 예전에 저장한 루틴의 공용 사진은 운동별 사진으로 바뀌고, 카탈로그에 없는 운동은 그대로 둔다.
    @MainActor
    func testStoredRoutinesSwitchToExercisePhotos() throws {
        let suite = "gymup.routine.photos.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let old = RoutineExercise(id: "shoulder", name: "숄더 프레스", imageAssetName: "ExerciseChalkPhoto",
                                  setCount: 4, repetitions: 10, weight: 40, restSeconds: 90)
        let custom = RoutineExercise(id: "my-move", name: "내 운동", imageAssetName: "ExerciseHeroPhoto",
                                     setCount: 3, repetitions: 10, weight: 0, restSeconds: 60)
        let routine = RoutinePlan(id: "r", name: "R", title: "R", exerciseCount: 2, durationMinutes: 30,
                                  lastPerformed: "", coverAssetName: "", isRecommended: false,
                                  exercises: [old, custom])
        defaults.set(try JSONEncoder().encode([routine]), forKey: "routine.plans.v1")

        let loaded = try XCTUnwrap(RoutineStore(defaults: defaults).routines.first)
        XCTAssertEqual(loaded.exercises.map(\.imageAssetName), ["Exercise-shoulder", "ExerciseHeroPhoto"])
        XCTAssertEqual(loaded.exercises[0].weight, 40)
    }
}
