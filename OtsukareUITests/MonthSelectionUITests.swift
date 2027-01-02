import XCTest

/// Month list "Auswählen" (wave 4, artboard 8c): only empty days can be ticked; the office day
/// books each of them with its own weekday's schedule.
final class MonthSelectionUITests: XCTestCase {
    func testSelectEmptyDaysAndBookOfficeDays() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launchEnvironment = ["OTSUKARE_COMPLIANCE": "1", "OTSUKARE_COMPLIANCE_FROM": Self.iso(Self.lastMonthStart)]
        app.launch()

        let previous = app.buttons["Vorheriger Monat"]
        XCTAssertTrue(previous.waitForExistence(timeout: 5))
        previous.tap()
        startSelection(app)
        XCTAssertTrue(app.staticTexts["Leere Tage antippen, dann einmal eintragen."].exists)

        app.buttons["selectAllEmpty"].tap()
        let count = app.staticTexts["selectionCount"]
        XCTAssertTrue(count.waitForExistence(timeout: 5))
        let selected = Int(count.label.split(separator: " ").first ?? "") ?? 0
        XCTAssertGreaterThan(selected, 10, count.label)
        XCTAssertTrue(app.descendants(matching: .any)["selectionBreakNotice"].exists,
                      "the standard schedule has no break: § 4 is named before booking")
        // The selection stays while paging months.
        app.buttons["Nächster Monat"].tap()
        XCTAssertEqual(app.staticTexts["selectionCount"].label, count.label)
        app.buttons["Vorheriger Monat"].tap()
        let book = app.buttons["bookOffice"]
        XCTAssertTrue(book.label.hasPrefix("Als Bürotag eintragen"), book.label)
        let late = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'gelten als nachgetragen'")).firstMatch
        XCTAssertTrue(late.exists, "past days count as entered late")
        book.tap()

        let toast = app.staticTexts["toast"]
        XCTAssertTrue(toast.waitForExistence(timeout: 5))
        XCTAssertEqual(toast.label, "\(selected) Tage eingetragen")
        XCTAssertFalse(app.buttons["endSelection"].exists, "booking ends the selection")

        // Nothing empty is left to select.
        startSelection(app)
        app.buttons["selectAllEmpty"].tap()
        XCTAssertEqual(app.staticTexts["selectionCount"].label, "0 Tage ausgewählt")
        XCTAssertFalse(app.buttons["bookOffice"].isEnabled)
        app.buttons["endSelection"].tap()
        XCTAssertTrue(app.buttons["Hinzufügen"].waitForExistence(timeout: 5))
    }

    /// A tapped row is ticked; a day with entries, today and later days cannot be. The toast undoes
    /// the booking.
    func testTapTicksOnlyEmptyPastDays() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launch()
        let day = Self.pastWeekday
        if Calendar.current.component(.month, from: day) != Calendar.current.component(.month, from: Date()) {
            app.buttons["Vorheriger Monat"].tap()
        }
        let row = app.dayRow("\(QuickWorkdayUITests.iso(day))")
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        startSelection(app)
        let today = app.dayRow("\(QuickWorkdayUITests.iso(Date()))")
        if today.exists { XCTAssertFalse(today.isEnabled, "work cannot be confirmed in advance") }
        row.tap()
        XCTAssertTrue(row.isSelected)
        XCTAssertEqual(app.staticTexts["selectionCount"].label, "1 Tag ausgewählt")
        row.tap()
        XCTAssertFalse(row.isSelected)
        row.tap()
        app.buttons["bookOffice"].tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains(QuickWorkdayUITests.times(day)), row.label)
        let undo = app.buttons["toastUndo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 3))
        undo.tap()
        XCTAssertTrue(waitFor { !row.label.contains(QuickWorkdayUITests.times(day)) }, "undo empties the day again")
        startSelection(app)
        // A toast at the bottom (the undo confirmation) takes the tap meant for a row down there.
        let toast = app.descendants(matching: .any)["toast"]
        if toast.exists { _ = toast.waitForNonExistence(timeout: 8) }
        scrollClearOfBar(row, in: app)
        row.tap()
        XCTAssertTrue(waitFor { row.isSelected })
        app.buttons["bookOffice"].tap()
        XCTAssertTrue(waitFor { row.label.contains(QuickWorkdayUITests.times(day)) })

        startSelection(app)
        XCTAssertFalse(row.isEnabled, "a day with entries is not selectable")
    }

    /// The last day of a month can be ticked: the list ends above the selection bar, not under it.
    func testLastDayOfMonthIsNotUnderTheSelectionBar() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launchEnvironment = ["OTSUKARE_COMPLIANCE": "1", "OTSUKARE_COMPLIANCE_FROM": Self.iso(Self.lastMonthStart)]
        app.launch()
        let previous = app.buttons["Vorheriger Monat"]
        XCTAssertTrue(previous.waitForExistence(timeout: 5))
        previous.tap()
        let last = Calendar.current.date(byAdding: .day, value: -1,
                                         to: Calendar.current.date(byAdding: .month, value: 1, to: Self.lastMonthStart)!)!
        let row = app.dayRow(Self.iso(last))
        startSelection(app)
        // Ticking days grows the bar (count, break and late notices): the list must follow.
        app.buttons["selectAllEmpty"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["selectionBreakNotice"].waitForExistence(timeout: 5))
        for _ in 0..<6 where !row.isHittable { app.swipeUp() }
        app.swipeUp()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        let bar = app.staticTexts["selectionCount"]
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(row.frame.maxY, bar.frame.minY, "the last row ends above the selection bar")
        // "Leere Tage auswählen" ticked it already: the tap takes the tick away, then gives it back.
        XCTAssertTrue(row.isSelected)
        row.tap()
        XCTAssertFalse(row.isSelected, "the last day of the month can be tapped")
        row.tap()
        XCTAssertTrue(row.isSelected)
    }

    /// With the month card unfolded the list still ends above it.
    func testLastRowEndsAboveTheUnfoldedMonthCard() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launch()
        let details = app.buttons["monthDetails"]
        XCTAssertTrue(details.waitForExistence(timeout: 5))
        details.tap()
        let calendar = Calendar.current
        let thisMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: Date()))!
        let last = calendar.date(byAdding: .day, value: -1, to: calendar.date(byAdding: .month, value: 1, to: thisMonth)!)!
        let row = app.dayRow(Self.iso(last))
        for _ in 0..<8 where !row.exists { app.swipeUp() }
        app.swipeUp()
        XCTAssertTrue(row.exists)
        XCTAssertLessThanOrEqual(row.frame.maxY, details.frame.minY, "the last row ends above the month card")
    }

    private func waitFor(_ condition: () -> Bool) -> Bool {
        for _ in 0..<20 {
            if condition() { return true }
            usleep(250_000)
        }
        return condition()
    }

    /// The latest Monday–Friday at least three days before today that is no fixed-date holiday. Not the
    /// day before today: at the end of a month that row sits under the selection bar and cannot be ticked.
    private static var pastWeekday: Date {
        var day = Calendar.current.date(byAdding: .day, value: -3, to: Date())!
        while !(2...6).contains(Calendar.current.component(.weekday, from: day)) || QuickWorkdayUITests.isFixedHoliday(day) {
            day = Calendar.current.date(byAdding: .day, value: -1, to: day)!
        }
        return day
    }

    /// A row that sits where the selection bar floats takes no tap (the bar gets it): scroll it clear.
    private func scrollClearOfBar(_ row: XCUIElement, in app: XCUIApplication) {
        let bar = app.staticTexts["selectionCount"]
        for _ in 0..<4 where row.frame.maxY > bar.frame.minY { app.swipeUp() }
    }

    private func startSelection(_ app: XCUIApplication) {
        let toast = app.descendants(matching: .any)["toast"]
        if toast.exists { _ = toast.waitForNonExistence(timeout: 6) }
        app.buttons["Hinzufügen"].tap()
        let start = app.buttons["startSelection"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.tap()
        XCTAssertTrue(app.buttons["endSelection"].waitForExistence(timeout: 5))
    }

    private static var lastMonthStart: Date {
        let calendar = Calendar.current
        let thisMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: Date()))!
        return calendar.date(byAdding: .month, value: -1, to: thisMonth)!
    }

    private static func iso(_ date: Date) -> String { QuickWorkdayUITests.iso(date) }
}
