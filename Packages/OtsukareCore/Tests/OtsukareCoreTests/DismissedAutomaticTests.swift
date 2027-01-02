import XCTest
@testable import OtsukareCore

/// A deleted automatic entry must not come back from the stays behind it.
final class DismissedAutomaticTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }()
    private let day = LocalDate(2031, 3, 3)

    private func at(_ date: LocalDate, _ hour: Int, _ minute: Int) -> Date {
        calendar.date(from: DateComponents(year: date.year, month: date.month, day: date.day, hour: hour, minute: minute))!
    }

    private func automaticRecord() throws -> DayRecord {
        let entry = try XCTUnwrap(LocationDay.entry(
            for: day, visits: [Visit(arrival: at(day, 8, 0), departure: at(day, 16, 30))], now: at(day.adding(days: 1), 9, 0),
            calendar: calendar, schedule: .standard, region: .bavaria))
        return DayRecord(date: day, targetSeconds: 0, entries: [entry])
    }

    func testDeletingTheAutomaticEntryIsDetected() throws {
        let before = try automaticRecord()
        var after = before
        after.entries = []
        XCTAssertTrue(LocationDay.deletedAutomatic(before: before, after: after))
    }

    func testConfirmingOrChangingKeepsTheEntryAndIsNoDeletion() throws {
        let before = try automaticRecord()
        var confirmed = before
        confirmed.entries[0].confirm(keepProvenance: false)
        XCTAssertFalse(LocationDay.deletedAutomatic(before: before, after: confirmed))
        var shortened = before
        shortened.entries[0].endSeconds = 15 * 3600
        XCTAssertFalse(LocationDay.deletedAutomatic(before: before, after: shortened))
    }

    func testDeletingAHandMadeEntryIsNoDeletionOfAnAutomaticOne() throws {
        var before = try automaticRecord()
        before.entries[0].confirm(keepProvenance: false)
        var after = before
        after.entries = []
        XCTAssertFalse(LocationDay.deletedAutomatic(before: before, after: after))
        XCTAssertFalse(LocationDay.deletedAutomatic(before: nil, after: after))
    }

    func testStaysKnownAtTheDeletionAreIgnoredAndLaterOnesCount() {
        let old = Visit(arrival: at(day, 8, 0), departure: at(day, 16, 30))
        let openAtDeletion = Visit(arrival: at(day, 17, 0), departure: nil)
        let later = Visit(arrival: at(day, 18, 0), departure: nil)
        let otherDay = Visit(arrival: at(day.adding(days: 1), 8, 0), departure: nil)
        let kept = LocationDay.undismissed([old, openAtDeletion, later, otherDay], on: day,
                                           dismissedAt: at(day, 17, 30), calendar: calendar)
        XCTAssertEqual(kept, [later, otherDay])
        XCTAssertEqual(LocationDay.undismissed([old], on: day, dismissedAt: nil, calendar: calendar), [old])
    }

    func testTheDismissalSurvivesABackupAndOldBackupsStillDecode() throws {
        var settings = Settings.default
        settings.dismissAutomatic(on: day, at: at(day, 17, 30))
        let data = try JSONEncoder().encode(settings)
        XCTAssertEqual(try JSONDecoder().decode(Settings.self, from: data).automaticDismissed(on: day), at(day, 17, 30))
        XCTAssertNil(try JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(Settings.default)).automaticDismissed(on: day))
        XCTAssertFalse(String(decoding: try JSONEncoder().encode(Settings.default), as: UTF8.self).contains("dismissedAutomatic"),
                       "settings that never used it encode as before")
    }

    func testOnlyRecentDaysAreKept() {
        var settings = Settings.default
        settings.dismissAutomatic(on: day, at: at(day, 17, 0))
        settings.dismissAutomatic(on: day.adding(days: 61), at: at(day.adding(days: 61), 17, 0))
        XCTAssertNil(settings.automaticDismissed(on: day))
        XCTAssertNotNil(settings.automaticDismissed(on: day.adding(days: 61)))
        settings.dismissAutomatic(on: day.adding(days: 61), at: at(day.adding(days: 61), 18, 0))
        XCTAssertEqual(settings.dismissedAutomatic.count, 1, "a second deletion on a day replaces the first")
    }
}
