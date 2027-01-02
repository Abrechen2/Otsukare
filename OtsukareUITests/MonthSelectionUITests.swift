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
        scrollIntoView(row, in: app)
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
        scrollIntoView(row, in: app)
        tickRow(row)
        app.buttons["bookOffice"].tap()
        XCTAssertTrue(waitFor { row.label.contains(QuickWorkdayUITests.times(day)) })

        startSelection(app)
        XCTAssertFalse(row.isEnabled, "a day with entries is not selectable")
    }

    private func waitFor(_ condition: () -> Bool) -> Bool {
        for _ in 0..<20 {
            if condition() { return true }
            usleep(250_000)
        }
        return condition()
    }

    /// The latest Monday–Friday before today that is not a fixed-date holiday.
    private static var pastWeekday: Date {
        var day = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        while !(2...6).contains(Calendar.current.component(.weekday, from: day)) || QuickWorkdayUITests.isFixedHoliday(day) {
            day = Calendar.current.date(byAdding: .day, value: -1, to: day)!
        }
        return day
    }

    /// The last day of a month sits at the bottom of the list, under the selection bar: scroll until it can be tapped.
    private func scrollIntoView(_ row: XCUIElement, in app: XCUIApplication) {
        var tries = 0
        while !row.isHittable && tries < 4 {
            app.swipeUp()
            tries += 1
        }
    }

    /// Ticks a day. The last day of a month can sit under the selection bar, so the tap moves up the row
    /// from the middle to its top edge until the day is ticked.
    private func tickRow(_ row: XCUIElement) {
        for offset in [0.5, 0.3, 0.15, 0.05] {
            row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: offset)).tap()
            if row.isSelected { return }
        }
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
