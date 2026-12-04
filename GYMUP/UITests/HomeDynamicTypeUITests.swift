import XCTest

final class HomeDynamicTypeUITests: XCTestCase {
    func testHomeRemainsReadableAtLargestTextSize() {
        let app = XCUIApplication.offline()
        app.launchArguments = [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
            "-onboarding.completed", "YES",
            "--uitest-ephemeral"
        ]
        app.launch()

        let homeTab = app.buttons["홈"]
        XCTAssertTrue(homeTab.waitForExistence(timeout: 15))

        // 헤더 제목이 성장 카드와 겹치지 않아야 한다.
        let title = app.staticTexts["오늘도 한 단계 위로"]
        let growthCard = app.buttons["home.growth"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertTrue(growthCard.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(title.frame.maxY, growthCard.frame.minY)

        let topScreenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        topScreenshot.name = "home-accessibility-xxxl-top"
        topScreenshot.lifetime = .keepAlways
        add(topScreenshot)

        // 마지막 루틴 카드까지 스크롤하면 탭바에 가려지지 않고 눌릴 수 있어야 한다.
        let todayRoutine = app.buttons["home.todayRoutine"]
        let scrollView = app.scrollViews.firstMatch
        for _ in 0..<10 {
            if todayRoutine.exists, todayRoutine.frame.maxY <= homeTab.frame.minY { break }
            scrollView.swipeUp()
        }
        XCTAssertTrue(todayRoutine.exists)
        XCTAssertLessThanOrEqual(todayRoutine.frame.maxY, homeTab.frame.minY)
        XCTAssertTrue(todayRoutine.isHittable)

        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "home-accessibility-xxxl-scrolled"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }
}
