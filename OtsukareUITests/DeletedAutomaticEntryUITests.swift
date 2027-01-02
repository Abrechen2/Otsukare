import XCTest

/// An automatic entry the user deleted stays deleted after the app is quit and started again (the stays
/// behind it are recomputed at launch), and a stay that begins later still makes its entry.
final class DeletedAutomaticEntryUITests: XCTestCase {
    private let today: String = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }()

    private func launch(store: String, visits: String?, events: String? = nil, documented: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launchEnvironment = ["OTSUKARE_STORE_FILE": store, "OTSUKARE_OFFICE": "48.07,11.68,150"]
        if let visits { app.launchEnvironment["OTSUKARE_FAKE_VISITS"] = visits }
        if documented { app.launchEnvironment["OTSUKARE_COMPLIANCE"] = "1" }
        if let events { app.launchEnvironment["OTSUKARE_REGION_EVENTS"] = events }
        app.launch()
        return app
    }

    func testDeletedAutomaticEntryDoesNotReturnAtTheNextLaunch() throws { try run(documented: false) }

    /// Documentation mode recomputes exact blocks through another path.
    func testDeletedAutomaticBlockDoesNotReturnAtTheNextLaunch() throws { try run(documented: true) }

    private func run(documented: Bool) throws {
        let now = Calendar.current.dateComponents([.hour, .minute], from: Date())
        try XCTSkipIf((now.hour ?? 0) * 60 + (now.minute ?? 0) < 75, "the one-hour stay must have ended today")
        let store = "deleted-auto-\(UUID().uuidString)"
        var app = launch(store: store, visits: "\(today) 00:05>\(today) 01:10", documented: documented)
        let entry = app.staticTexts.matching(NSPredicate(format: "label MATCHES '^[0-9]{2}:[0-9]{2}–[0-9]{2}:[0-9]{2}$'")).firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 5), "the stays make an automatic entry")

        app.dayRow(today).tap()
        let block = app.buttons.matching(NSPredicate(format: "label CONTAINS '00:'")).firstMatch
        XCTAssertTrue(block.waitForExistence(timeout: 5))
        block.tap()
        let delete = app.buttons["deleteEntry"]
        XCTAssertTrue(app.scrollTo(delete))
        delete.tap()
        app.buttons["Sichern"].tap()
        XCTAssertTrue(entry.waitForNonExistence(timeout: 5), "deleted")

        app.terminate()
        app = launch(store: store, visits: nil, documented: documented)
        XCTAssertTrue(app.buttons["Hinzufügen"].waitForExistence(timeout: 5))
        sleep(2)
        XCTAssertFalse(entry.exists, "the deleted automatic entry came back at launch")
        app.terminate()

        // A real visit after the deletion is still recorded on the same day.
        app = launch(store: store, visits: nil, events: "enter", documented: documented)
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'läuft seit'"))
            .firstMatch.waitForExistence(timeout: 8), "a new stay makes its entry")
    }
}
