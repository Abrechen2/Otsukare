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
        XCTAssertEqual(LocationDay.deletedAutomatic(before: before, after: after), before.entries)
    }

    func testConfirmingOrChangingKeepsTheEntryAndIsNoDeletion() throws {
        let before = try automaticRecord()
        var confirmed = before
        confirmed.entries[0].confirm(keepProvenance: false)
        XCTAssertTrue(LocationDay.deletedAutomatic(before: before, after: confirmed).isEmpty)
        var shortened = before
        shortened.entries[0].endSeconds = 15 * 3600
        XCTAssertTrue(LocationDay.deletedAutomatic(before: before, after: shortened).isEmpty)
    }

    func testDeletingAHandMadeEntryIsNoDeletionOfAnAutomaticOne() throws {
        var before = try automaticRecord()
        before.entries[0].confirm(keepProvenance: false)
        var after = before
        after.entries = []
        XCTAssertTrue(LocationDay.deletedAutomatic(before: before, after: after).isEmpty)
        XCTAssertTrue(LocationDay.deletedAutomatic(before: nil, after: after).isEmpty)
    }

    /// Exact (documented day) unless `rounded`.
    private func span(_ start: (Int, Int), _ end: (Int, Int)?, deletedAt: Date, rounded: Bool = false) -> DismissedAutomaticSpan {
        DismissedAutomaticSpan(date: day, startSeconds: start.0 * 3600 + start.1 * 60,
                               endSeconds: end.map { $0.0 * 3600 + $0.1 * 60 }, at: deletedAt,
                               toleranceSeconds: rounded ? LocationDay.roundingTolerance : nil)
    }

    /// Only the stay behind the deleted short block goes; the morning's work stays, and a stay that
    /// begins after the deletion makes its own entry.
    func testDeletingTheShortBlockKeepsTheOtherStays() {
        let morning = Visit(arrival: at(day, 8, 0), departure: at(day, 12, 0))
        let short = Visit(arrival: at(day, 12, 30), departure: at(day, 12, 35))
        let afternoon = Visit(arrival: at(day, 13, 0), departure: nil)
        let dismissals = [span((12, 30), (12, 35), deletedAt: at(day, 12, 40))]
        XCTAssertEqual(LocationDay.undismissed([morning, short, afternoon], dismissals: dismissals, calendar: calendar),
                       [morning, afternoon])
    }

    /// In the office since 13:00, the short morning block is deleted at 14:00: the running stay is not its own.
    func testARunningStayIsNotTheDeletedMorningBlock() {
        let short = Visit(arrival: at(day, 9, 0), departure: at(day, 9, 5))
        let running = Visit(arrival: at(day, 13, 0), departure: nil)
        let dismissals = [span((9, 0), (9, 5), deletedAt: at(day, 14, 0))]
        XCTAssertEqual(LocationDay.undismissed([short, running], dismissals: dismissals, calendar: calendar), [running])
    }

    /// A running entry that is deleted takes the stays that had begun by then, not the ones after.
    func testDeletingARunningEntryTakesTheStaysBegunByThen() {
        let first = Visit(arrival: at(day, 8, 0), departure: at(day, 11, 0))
        let running = Visit(arrival: at(day, 13, 0), departure: nil)
        let later = Visit(arrival: at(day, 15, 0), departure: nil)
        let dismissals = [span((13, 0), nil, deletedAt: at(day, 14, 0))]
        XCTAssertEqual(LocationDay.undismissed([first, running, later], dismissals: dismissals, calendar: calendar), [first, later])
    }

    /// One block built from several stays (first arrival to last departure) takes all of them.
    func testABlockOfSeveralStaysTakesAllOfThem() {
        let one = Visit(arrival: at(day, 8, 2), departure: at(day, 11, 58))
        let two = Visit(arrival: at(day, 12, 31), departure: at(day, 16, 29))
        let dismissals = [span((8, 0), (16, 30), deletedAt: at(day, 17, 0))]
        XCTAssertTrue(LocationDay.undismissed([one, two], dismissals: dismissals, calendar: calendar).isEmpty)
    }

    /// Entries of an ordinary day are rounded to five minutes: a stay still belongs to its entry.
    func testRoundingDoesNotLoseTheStay() {
        let stay = Visit(arrival: at(day, 8, 32), departure: at(day, 16, 42))
        let dismissals = [span((8, 35), (16, 40), deletedAt: at(day, 17, 0), rounded: true)]
        XCTAssertTrue(LocationDay.undismissed([stay], dismissals: dismissals, calendar: calendar).isEmpty)
    }

    /// A template proposal (swipe "Arbeit") is not a stay: deleting it must not hide the real office time.
    func testDeletingATemplateProposalIsNoDeletionOfAStay() throws {
        var before = try automaticRecord()
        before.entries[0].origin = EntryOrigin(source: .template, uncertain: [])
        var after = before
        after.entries = []
        XCTAssertTrue(LocationDay.deletedAutomatic(before: before, after: after).isEmpty)
    }

    /// On a documented day the blocks are exact: a stay two minutes from the deleted block stays.
    func testExactDayKeepsAStayTwoMinutesAway() {
        let morning = Visit(arrival: at(day, 7, 0), departure: at(day, 10, 0))
        let short = Visit(arrival: at(day, 10, 2), departure: at(day, 10, 7))
        let exact = [span((10, 2), (10, 7), deletedAt: at(day, 10, 30))]
        XCTAssertEqual(LocationDay.undismissed([morning, short], dismissals: exact, calendar: calendar), [morning])
        let rounded = [span((10, 0), (10, 5), deletedAt: at(day, 10, 30), rounded: true)]
        XCTAssertEqual(LocationDay.undismissed([morning, short], dismissals: rounded, calendar: calendar), [],
                       "an ordinary day rounds to five minutes and cannot tell them apart")
    }

    func testOtherDaysAreUntouched() {
        let other = Visit(arrival: at(day.adding(days: 1), 8, 0), departure: at(day.adding(days: 1), 9, 0))
        let dismissals = [span((8, 0), (9, 0), deletedAt: at(day, 17, 0))]
        XCTAssertEqual(LocationDay.undismissed([other], dismissals: dismissals, calendar: calendar), [other])
        XCTAssertEqual(LocationDay.undismissed([other], dismissals: [], calendar: calendar), [other])
    }

    func testTheDismissalSurvivesABackupAndOldBackupsStillDecode() throws {
        var settings = Settings.default
        let entry = try XCTUnwrap(try automaticRecord().entries.first)
        settings.dismissAutomatic(entry, on: day, at: at(day, 17, 30), rounded: true)
        let data = try JSONEncoder().encode(settings)
        let back = try JSONDecoder().decode(Settings.self, from: data)
        XCTAssertEqual(back.automaticDismissals(on: day).count, 1)
        XCTAssertEqual(back, settings)
        XCTAssertTrue(try JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(Settings.default))
            .automaticDismissals(on: day).isEmpty)
        XCTAssertFalse(String(decoding: try JSONEncoder().encode(Settings.default), as: UTF8.self).contains("dismissedAutomatic"),
                       "settings that never used it encode as before")
    }

    func testOnlyRecentDaysAreKeptAndTheSameSpanIsNotKeptTwice() throws {
        var settings = Settings.default
        let entry = try XCTUnwrap(try automaticRecord().entries.first)
        settings.dismissAutomatic(entry, on: day, at: at(day, 17, 0), rounded: true)
        settings.dismissAutomatic(entry, on: day.adding(days: 61), at: at(day.adding(days: 61), 17, 0), rounded: true)
        XCTAssertTrue(settings.automaticDismissals(on: day).isEmpty)
        XCTAssertEqual(settings.automaticDismissals(on: day.adding(days: 61)).count, 1)
        settings.dismissAutomatic(entry, on: day.adding(days: 61), at: at(day.adding(days: 61), 18, 0), rounded: true)
        XCTAssertEqual(settings.dismissedAutomatic.count, 1)
    }
}
