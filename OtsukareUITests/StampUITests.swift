import XCTest

/// Documentation mode: stamping in, switching the activity and stamping out on the month page.
final class StampUITests: XCTestCase {
    private func shows(_ app: XCUIApplication, _ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    func testStampInSwitchAndOut() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launchEnvironment = ["OTSUKARE_COMPLIANCE": "1"]
        app.launch()

        let stampIn = app.buttons["stampIn"]
        XCTAssertTrue(stampIn.waitForExistence(timeout: 5))
        stampIn.tap()
        XCTAssertTrue(shows(app, "seit").waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["stampBreak"].exists)
        snapshot(app, "stamp-running")

        let activity = app.buttons["stampActivity"]
        XCTAssertTrue(activity.label.contains("Arbeit"), activity.label)
        activity.tap()
        XCTAssertTrue(app.buttons["Geschäftsessen"].waitForExistence(timeout: 5))
        let travel = app.buttons["Reise passiv"]
        XCTAssertTrue(travel.exists)
        travel.tap()
        XCTAssertTrue(app.buttons["stampActivity"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["stampActivity"].label.contains("Reise passiv"), app.buttons["stampActivity"].label)

        app.buttons["stampOut"].tap()
        XCTAssertTrue(stampIn.waitForExistence(timeout: 5))
        let blocks = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "^[0-9]{2}:[0-9]{2}–[0-9]{2}:[0-9]{2}$"))
        XCTAssertEqual(blocks.count, 2, "work block and travel block in today's row")
    }

    /// The card, the day's row and the forecast name the same start minute. The stamp is made in the
    /// second half of a minute, where cutting the seconds and rounding them differ.
    func testCardAndRowShowTheSameStartMinute() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launchEnvironment = ["OTSUKARE_COMPLIANCE": "1"]
        app.launch()
        let stampIn = app.buttons["stampIn"]
        XCTAssertTrue(stampIn.waitForExistence(timeout: 5))
        let second = Calendar.current.component(.second, from: Date())
        if second < 35 || second > 55 { sleep(UInt32((35 - second + 60) % 60)) }
        stampIn.tap()
        let since = shows(app, "seit ")
        XCTAssertTrue(since.waitForExistence(timeout: 5))
        let card = since.label.components(separatedBy: "seit ").last?.prefix(5) ?? ""
        let row = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "^[0-9]{2}:[0-9]{2}–\\?$")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertEqual(String(card), String(row.label.prefix(5)), "card \(since.label) vs row \(row.label)")
    }

    private func snapshot(_ app: XCUIApplication, _ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] else { return }
        try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
    }

    func testMonthlyDetails() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launch()
        let button = app.buttons["monthDetails"]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        XCTAssertFalse(shows(app, "Ist Monat").exists)
        button.tap()
        XCTAssertTrue(shows(app, "Ist Monat").waitForExistence(timeout: 3))
        button.tap()
        XCTAssertFalse(shows(app, "Ist Monat").exists)
    }

    func testCardHiddenWithoutTheMode() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launch()
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["stampIn"].exists)
    }
}
