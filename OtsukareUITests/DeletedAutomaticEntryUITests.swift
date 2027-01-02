import XCTest

/// An automatic entry the user deleted stays deleted after the app is quit and started again (the stays
/// behind it are recomputed at launch), and a stay that begins later still makes its entry.
/// The office is far from the location `tools/ui-test.sh` simulates, so the phone's own region events do not
/// add stays; a test that needs an open stay to survive a launch puts the office at the simulated location.
final class DeletedAutomaticEntryUITests: XCTestCase {
    private static let farOffice = "48.07,11.68,150"
    private static let simulatedLocationOffice = "52.52,13.405,150"

    private let today: String = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }()

    private func launch(store: String, visits: String?, events: String? = nil, documented: Bool = false,
                        eachStay: Bool = false, office: String = DeletedAutomaticEntryUITests.farOffice) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launchEnvironment = ["OTSUKARE_STORE_FILE": store, "OTSUKARE_OFFICE": office]
        if let visits { app.launchEnvironment["OTSUKARE_FAKE_VISITS"] = visits }
        if documented { app.launchEnvironment["OTSUKARE_COMPLIANCE"] = "1" }
        if eachStay { app.launchEnvironment["OTSUKARE_COMPLIANCE_EACH_STAY"] = "1" }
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

    private func text(_ app: XCUIApplication, beginsWith prefix: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    private func deleteBlock(_ app: XCUIApplication, containing time: String) {
        app.dayRow(today).tap()
        let block = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", time)).firstMatch
        XCTAssertTrue(block.waitForExistence(timeout: 5))
        block.tap()
        let delete = app.buttons["deleteEntry"]
        XCTAssertTrue(app.scrollTo(delete))
        delete.tap()
        app.buttons["Sichern"].tap()
    }

    private func skipBefore(minutes: Int) throws {
        let now = Calendar.current.dateComponents([.hour, .minute], from: Date())
        try XCTSkipIf((now.hour ?? 0) * 60 + (now.minute ?? 0) < minutes, "the earlier stays must have ended today")
    }

    /// Documentation mode, one block per stay: deleting only the short block keeps the morning's work
    /// when a new stay begins later.
    func testDeletingTheShortBlockKeepsTheOtherBlock() throws {
        try skipBefore(minutes: 70)
        let store = "deleted-short-\(UUID().uuidString)"
        var app = launch(store: store, visits: "\(today) 00:05>\(today) 00:40|\(today) 00:50>\(today) 00:55",
                         documented: true, eachStay: true)
        XCTAssertTrue(text(app, beginsWith: "00:05–00:40").waitForExistence(timeout: 5))
        XCTAssertTrue(text(app, beginsWith: "00:50–00:55").exists)
        deleteBlock(app, containing: "00:50")
        XCTAssertTrue(text(app, beginsWith: "00:50–00:55").waitForNonExistence(timeout: 5))
        app.terminate()

        // A stay that begins after the deleted block (it is already over, so no event is needed).
        app = launch(store: store, visits: "\(today) 00:58>\(today) 01:05", documented: true, eachStay: true)
        XCTAssertTrue(text(app, beginsWith: "00:58–01:05").waitForExistence(timeout: 8), "the new stay makes its block")
        XCTAssertTrue(text(app, beginsWith: "00:05–00:40").exists, "the morning's block is still there")
        XCTAssertFalse(text(app, beginsWith: "00:50–00:55").exists, "the deleted block stays deleted")
    }

    /// In the office since the morning, the short earlier block is deleted: the running stay is not part
    /// of it and still gives its block when the person leaves.
    func testDeletingAnEarlierBlockKeepsTheRunningStay() throws {
        try skipBefore(minutes: 70)
        let store = "deleted-running-\(UUID().uuidString)"
        var app = launch(store: store, visits: "\(today) 00:05>\(today) 00:10|\(today) 00:30", documented: true, eachStay: true,
                         office: Self.simulatedLocationOffice)
        XCTAssertTrue(text(app, beginsWith: "00:05–00:10").waitForExistence(timeout: 5))
        deleteBlock(app, containing: "00:05")
        XCTAssertTrue(text(app, beginsWith: "00:05–00:10").waitForNonExistence(timeout: 5))
        app.terminate()

        app = launch(store: store, visits: nil, events: "exit", documented: true, eachStay: true,
                     office: Self.simulatedLocationOffice)
        XCTAssertTrue(text(app, beginsWith: "00:30–").waitForExistence(timeout: 8), "the stay that began at 00:30 is recorded")
        XCTAssertFalse(text(app, beginsWith: "00:05–00:10").exists)
    }
}
