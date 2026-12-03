import XCTest

extension XCUIApplication {
    /// 실제 서버에 연결하지 않는 앱을 만든다. Debug 빌드가 배포 서버를 쓰더라도
    /// UI 테스트 결과가 서버 데이터나 서버 상태에 따라 달라지지 않게 한다.
    static func offline() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["GYMUP_UI_TEST_OFFLINE"] = "1"
        return app
    }
}
