import XCTest
@testable import OtsukareCore

final class BackupRotationTests: XCTestCase {
    func testFileNames() {
        XCTAssertEqual(BackupRotation.latestName, "Otsukare-Sicherung.json")
        XCTAssertEqual(BackupRotation.dailyName(LocalDate(2026, 10, 21)), "Otsukare-Sicherung-2026-10-21.json")
    }

    func testKeepsThirtyDaysAndIgnoresOtherFiles() {
        let today = LocalDate(2026, 10, 21)
        let names = [
            "Otsukare-Sicherung.json",
            "Otsukare-Sicherung-2026-10-21.json",
            "Otsukare-Sicherung-2026-09-22.json", // 29 days ago: keep (30 files incl. today)
            "Otsukare-Sicherung-2026-09-21.json", // 30 days ago: delete
            "Otsukare-Sicherung-2025-01-01.json",
            "Otsukare-Sicherung-kaputt.json",
            "Notizen.txt",
        ]
        XCTAssertEqual(BackupRotation.namesToDelete(existing: names, today: today),
                       ["Otsukare-Sicherung-2025-01-01.json", "Otsukare-Sicherung-2026-09-21.json"])
    }

    /// The app was called Toki until 1.0.3; its daily files must still age out.
    func testDailyFilesUnderTheFormerNameAreStillRotated() {
        let names = ["Toki-Sicherung-2025-01-01.json", "Toki-Sicherung.json"]
        XCTAssertEqual(BackupRotation.namesToDelete(existing: names, today: LocalDate(2026, 12, 10)),
                       ["Toki-Sicherung-2025-01-01.json"])
    }

    func testEmptyDataIsNeverWrittenAutomatically() {
        XCTAssertFalse(BackupRotation.shouldWrite(Snapshot(settings: .default, days: [])))
        let day = DayRecord(date: LocalDate(2026, 10, 21), targetSeconds: 0, entries: [TimeEntry(kind: .vacation)])
        XCTAssertTrue(BackupRotation.shouldWrite(Snapshot(settings: .default, days: [day])))
    }
}
