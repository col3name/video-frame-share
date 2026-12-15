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
        XCTAssertTrue(app.descendants(matching: .any)["shareSearch"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["Saved Messages"].tap()
        XCTAssertTrue(app.buttons["Send Video"].isEnabled)
        app.buttons["Send Video"].tap()
        XCTAssertTrue(share.waitForExistence(timeout: 5))
        share.tap()
        app.buttons["This Frame"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["shareSearch"].firstMatch.waitForExistence(timeout: 5))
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

    func testViewerControlsHideAndReveal() throws {
        let app = XCUIApplication()
        app.launch()
        let play = app.buttons["Play"]
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        let background = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.30))
        background.tap()
        let hidden = NSPredicate(format: "hittable == false")
        expectation(for: hidden, evaluatedWith: play)
        waitForExpectations(timeout: 5)
        background.tap()
        let visible = NSPredicate(format: "hittable == true")
        expectation(for: visible, evaluatedWith: play)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(app.buttons["Share"].isHittable)
    }

    func testHoldAndDragVideoTimeline() throws {
        let app = XCUIApplication()
        app.launch()
        let timeline = app.descendants(matching: .any)["Video position"].firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 10))
        let initialValue = timeline.value as? String
        let start = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5))
        let end = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.5))
        start.press(forDuration: 0.5, thenDragTo: end)
        XCTAssertNotEqual(timeline.value as? String, initialValue)
    }
    func testChatNavigationAndShareSearch() throws {
        let app = XCUIApplication()
        app.launch()
        let back = app.buttons["Back"]
        XCTAssertTrue(back.waitForExistence(timeout: 10))
        back.tap()
        let open = app.buttons["Open video"]
        XCTAssertTrue(open.waitForExistence(timeout: 5))
        open.tap()
        let share = app.buttons["Share"]
        XCTAssertTrue(share.waitForExistence(timeout: 5))
        share.tap()
        app.buttons["This Video"].tap()
        let search = app.descendants(matching: .any)["shareSearch"].firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Share sheet"
        attachment.lifetime = .keepAlways
        add(attachment)
        search.tap()
        search.typeText("Maya")
        let maya = app.buttons["Maya"]
        XCTAssertTrue(maya.waitForExistence(timeout: 5))
        maya.tap()
        XCTAssertTrue(maya.isSelected)
        app.buttons["Send Video"].tap()
        XCTAssertTrue(share.waitForExistence(timeout: 5))
    }

}
