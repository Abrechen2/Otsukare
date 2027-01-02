import XCTest
@testable import OtsukareCore

final class SafetyCopyTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("safety-\(UUID().uuidString)")
    }

    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    private func snapshot(days: Int) -> Snapshot {
        let (settings, _) = ReferenceMonth.make()
        let records = (0..<days).map { DayRecord(date: LocalDate(2026, 3, 1).adding(days: $0), targetSeconds: 28_800, entries: []) }
        return Snapshot(settings: settings, days: records)
    }

    func testWritesACopyThatReadsBackIdentical() throws {
        let original = snapshot(days: 5)
        let url = try SafetyCopy.write(original, to: dir, at: Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertEqual(try Snapshot.decode(Data(contentsOf: url)).days, original.days)
        XCTAssertNotEqual(url.lastPathComponent, BackupRotation.latestName)
        XCTAssertNil(BackupRotation.namesToDelete(existing: [url.lastPathComponent], today: LocalDate(2099, 1, 1)).first,
                     "the automatic backup's rotation must never delete a safety copy")
    }

    func testFailsWhenTheFolderCannotBeUsed() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("not-a-folder-\(UUID().uuidString)")
        try Data().write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        XCTAssertThrowsError(try SafetyCopy.write(snapshot(days: 2), to: file))
    }

    func testTwoCopiesOnOneDayKeepApart() throws {
        let a = try SafetyCopy.write(snapshot(days: 1), to: dir, at: Date(timeIntervalSince1970: 1_800_000_000))
        let b = try SafetyCopy.write(snapshot(days: 2), to: dir, at: Date(timeIntervalSince1970: 1_800_000_060))
        XCTAssertNotEqual(a, b)
    }

    func testExpiry() {
        let made = LocalDate(2026, 12, 1)
        let name = SafetyCopy.name(at: Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 9))!)
        XCTAssertEqual(SafetyCopy.day(ofName: name), made)
        XCTAssertEqual(SafetyCopy.expiry(of: made), made.adding(days: SafetyCopy.keepDays))
        XCTAssertEqual(SafetyCopy.namesToDelete(existing: [name], today: made.adding(days: SafetyCopy.keepDays - 1)), [])
        XCTAssertEqual(SafetyCopy.namesToDelete(existing: [name], today: made.adding(days: SafetyCopy.keepDays)), [name])
    }

    func testPruneKeepsOtherFilesAndValidCopies() throws {
        let old = try SafetyCopy.write(snapshot(days: 1), to: dir, at: Date(timeIntervalSince1970: 1_700_000_000))
        let fresh = try SafetyCopy.write(snapshot(days: 1), to: dir, at: Date())
        let other = dir.appendingPathComponent("Notiz.txt")
        try Data("x".utf8).write(to: other)
        let kept = SafetyCopy.prune(in: dir, today: LocalDate(date: Date(), calendar: .current))
        XCTAssertEqual(kept, [fresh])
        XCTAssertFalse(FileManager.default.fileExists(atPath: old.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: other.path))
    }

    func testImpactNamesPeriodDaysAndStatements() {
        let impact = RestoreImpact(snapshot(days: 3))
        XCTAssertEqual(impact.firstDate, LocalDate(2026, 3, 1))
        XCTAssertEqual(impact.lastDate, LocalDate(2026, 3, 3))
        XCTAssertEqual(impact.dayCount, 3)
        XCTAssertEqual(impact.statementCount, 0)
    }

    func testAnAppWithSettingsButNoDaysStillHasSomethingToLose() {
        var settings = Settings.default
        settings.jobName = "Second job"
        let snapshot = Snapshot(settings: settings, days: [])
        XCTAssertFalse(BackupRotation.shouldWrite(snapshot), "the automatic backup guard looks at days only")
        XCTAssertTrue(SafetyCopy.hasContent(snapshot), "a restore would replace these settings")
    }

    func testAFreshAppHasNothingToLose() {
        XCTAssertFalse(SafetyCopy.hasContent(Snapshot(settings: .default, days: [])))
    }
}
