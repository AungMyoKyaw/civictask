import XCTest

final class CivicTaskiOSUITests: XCTestCase {
    @MainActor
    func testTodayInlineComposerAndAccessibility() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5))
        XCTAssertTrue(app.buttons["Quick Capture Task"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Command Palette"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.buttons["Today"].exists)
        XCTAssertTrue(app.tabBars.buttons["Projects"].exists)

        // Tap + to open the Reminders-style inline composer directly inside Today
        app.buttons["Quick Capture Task"].tap()
        XCTAssertTrue(app.textFields["New Task"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Cancel new task"].exists)
        app.buttons["Cancel new task"].tap()
    }
}
