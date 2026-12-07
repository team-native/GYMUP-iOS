import XCTest
@testable import GYMUP

final class PreviousRecordSetsTests: XCTestCase {
    /// 지금 서버처럼 대표 세트 하나만 오면 그 세트 줄에만 이전 기록이 붙는다.
    func testSingleRecordShowsOnlyOnItsSetRow() throws {
        let json = Data("""
        {"exerciseId":"bench","hasPreviousRecord":true,"weight":177.5,"reps":7,"setIndex":2,"performedAt":"2026-12-07T04:46:09Z"}
        """.utf8)
        let response = try JSONDecoder().decode(PreviousExerciseRecordResponse.self, from: json)
        let record = try XCTUnwrap(WorkoutSessionPreviousRecord(response: response))

        XCTAssertNil(response.sets)
        XCTAssertNil(record.performance(forSetNumber: 1))
        XCTAssertEqual(record.performance(forSetNumber: 2), "177.5 × 7")
    }

    /// 서버가 `sets`를 주면 세트마다 같은 번호의 지난 기록을 보여 준다.
    func testSetsArrayFillsEverySetRow() throws {
        let json = Data("""
        {"exerciseId":"bench","hasPreviousRecord":true,"weight":177.5,"reps":7,"setIndex":2,"performedAt":"2026-12-07T04:46:09Z",
         "sets":[{"setIndex":1,"weight":170,"reps":8},{"setIndex":2,"weight":177.5,"reps":7},{"setIndex":3,"weight":60,"reps":10}]}
        """.utf8)
        let response = try JSONDecoder().decode(PreviousExerciseRecordResponse.self, from: json)
        let record = try XCTUnwrap(WorkoutSessionPreviousRecord(response: response))

        XCTAssertEqual(record.performance(forSetNumber: 1), "170 × 8")
        XCTAssertEqual(record.performance(forSetNumber: 2), "177.5 × 7")
        XCTAssertEqual(record.performance(forSetNumber: 3), "60 × 10")
        XCTAssertNil(record.performance(forSetNumber: 4))
        XCTAssertEqual(record.title, "이전 · 12월 7일 177.5kg × 7")
    }
}
