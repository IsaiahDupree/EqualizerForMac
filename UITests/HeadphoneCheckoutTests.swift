import XCTest

/// Run under the isolated MenuBar scheme. No transactions or capture requests.
@MainActor
final class HeadphoneCheckoutTests: XCTestCase {
    func testCheckoutUsesOneSheetAndReturnsToTheSameSearch() {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.isaiahdupree.SonanceEQ.MenuBarAccessTests")
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        defer { app.terminate() }
        XCTAssertTrue(app.buttons["Headphones"].waitForExistence(timeout: 10))
        app.buttons["Headphones"].click()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.click()
        app.typeText("WH1000XM5")
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@",
                                                  "Sony WH-1000XM5", "Rtings")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertEqual(app.sheets.count, 1)
        row.click()
        let back = app.buttons["Not now"]
        XCTAssertTrue(back.waitForExistence(timeout: 8))
        XCTAssertEqual(app.sheets.count, 1)
        XCTAssertTrue(app.staticTexts["Rtings"].exists)
        XCTAssertTrue(app.buttons["Restore Purchase"].isHittable)
        back.click()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertEqual(field.value as? String, "WH1000XM5")
        XCTAssertEqual(app.sheets.count, 1)
        app.buttons["Done"].click()
        XCTAssertTrue(app.buttons["Start EQ"].waitForExistence(timeout: 5))
    }
}
