import XCTest

final class PlayerFlowTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testPlayerMenusAndShare() throws {
        let app = XCUIApplication()
        app.launch()
        let more = app.buttons["More"]
        XCTAssertTrue(more.waitForExistence(timeout: 10))
        more.tap()
        XCTAssertTrue(app.buttons["Save Frame to Photos"].waitForExistence(timeout: 5))
        app.buttons["Save Frame to Photos"].tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons["kTCCServicePhotosAdd-allow-button"].firstMatch
        if allow.exists { allow.tap() }
        XCTAssertTrue(app.staticTexts["saveConfirmation"].waitForExistence(timeout: 4))
        let share = app.buttons["Share"]
        XCTAssertTrue(share.waitForExistence(timeout: 8))
        share.tap()
        XCTAssertTrue(app.buttons["This Video"].waitForExistence(timeout: 5))
        app.buttons["This Video"].tap()
        XCTAssertTrue(app.textFields["Search"].waitForExistence(timeout: 5))
        app.buttons["Saved Messages"].tap()
        XCTAssertTrue(app.buttons["Send Video"].isEnabled)
        app.buttons["Send Video"].tap()
        XCTAssertTrue(share.waitForExistence(timeout: 5))
        share.tap()
        app.buttons["This Frame"].tap()
        XCTAssertTrue(app.textFields["Search"].waitForExistence(timeout: 5))
        app.buttons["Close"].tap()
    }

    func testPlaybackAndSpeed() throws {
        let app = XCUIApplication()
        app.launch()
        let play = app.buttons["Play"]
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        play.tap()
        let pause = app.buttons["Pause"]
        XCTAssertTrue(pause.waitForExistence(timeout: 5))
        pause.tap()
        app.buttons["Playback speed"].tap()
        XCTAssertTrue(app.buttons["1.5×"].waitForExistence(timeout: 5))
        app.buttons["1.5×"].tap()
    }
}
