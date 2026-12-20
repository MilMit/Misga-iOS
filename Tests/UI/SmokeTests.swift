import XCTest

final class SmokeTests: XCTestCase {
    func testLaunchGuideAndLocalDecision() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages","(en)","-AppleLocale","en_US"]
        app.launch()
        if app.navigationBars["Setup guide"].exists { app.navigationBars.buttons.element(boundBy: 0).tap() }
        XCTAssertTrue(app.navigationBars["Misga"].waitForExistence(timeout: 10))
        app.staticTexts["Test Lab"].tap()
        app.staticTexts["Run local test"].tap()
        let alert = app.alerts.firstMatch
        alert.textFields.element(boundBy: 0).tap()
        alert.textFields.element(boundBy: 0).typeText("10001234")
        alert.textFields.element(boundBy: 1).tap()
        alert.textFields.element(boundBy: 1).typeText("OTP: 123456")
        alert.buttons["Test"].tap()
        XCTAssertTrue(app.staticTexts["Result"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Essential message structure")).firstMatch.exists)
    }
}

extension SmokeTests {
    func testSenderSettingSurvivesRelaunch() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages","(en)","-AppleLocale","en_US"]
        app.launch()
        if app.navigationBars["Setup guide"].exists { app.navigationBars.buttons.element(boundBy: 0).tap() }
        let token = "Fixture-" + String(UUID().uuidString.prefix(8))
        app.staticTexts["Sender preferences"].tap()
        app.staticTexts["Add sender"].tap()
        app.alerts.textFields.firstMatch.tap()
        app.alerts.textFields.firstMatch.typeText(token)
        app.alerts.buttons["junk"].tap()
        XCTAssertTrue(app.staticTexts[token].waitForExistence(timeout: 5))
        app.terminate(); app.launch()
        app.staticTexts["Test Lab"].tap()
        app.staticTexts["Run local test"].tap()
        let form = app.alerts.firstMatch
        form.textFields.element(boundBy: 0).tap()
        form.textFields.element(boundBy: 0).typeText(token)
        form.textFields.element(boundBy: 1).tap()
        form.textFields.element(boundBy: 1).typeText("ordinary message")
        form.buttons["Test"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Sender preference")).firstMatch.waitForExistence(timeout: 5))
    }
}

extension SmokeTests {
    func testCaptureREADMEViews() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages","(en)","-AppleLocale","en_US"]
        app.launch()
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        if app.navigationBars["Setup guide"].waitForExistence(timeout: 8) {
            capture("Setup Guide")
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }
        XCTAssertTrue(app.navigationBars["Misga"].waitForExistence(timeout: 8))
        capture("Home")
        app.staticTexts["Filter Studio"].tap()
        XCTAssertTrue(app.navigationBars["Filter Studio"].waitForExistence(timeout: 5))
        capture("Filter Studio")
    }
}
