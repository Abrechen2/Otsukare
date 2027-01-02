import XCTest
@testable import OtsukareCore

final class ArchiveForgetTests: XCTestCase {
    private let normal = "Otsukare-Nachweis-2026-12-v1.pdf"
    private let unique = "Otsukare-Nachweis-2026-12-v1-202612311200.pdf"

    func testRemovesExactlyTheRecordedFileEvenWhenItIsNotThereAnymore() {
        // The unique file was moved out by iCloud or deleted, a foreign file holds the normal normal.
        let plan = ArchiveForget.plan(name: normal, unique: unique, written: unique, wasArchived: true) { $0 == normal }
        XCTAssertEqual(plan, .remove(unique))
    }

    func testRemovesTheNormalNameWhenThatIsWhatWasWritten() {
        let plan = ArchiveForget.plan(name: normal, unique: unique, written: normal, wasArchived: true) { _ in true }
        XCTAssertEqual(plan, .remove(normal))
    }

    func testOldRecordWithTheUniqueFileThereRemovesIt() {
        let plan = ArchiveForget.plan(name: normal, unique: unique, written: nil, wasArchived: true) { $0 == unique || $0 == normal }
        XCTAssertEqual(plan, .remove(unique))
    }

    func testOldRecordWithoutTheUniqueFileLeavesTheNormalNameAlone() {
        let plan = ArchiveForget.plan(name: normal, unique: unique, written: nil, wasArchived: true) { $0 == normal }
        XCTAssertEqual(plan, .keep(normal))
    }

    func testNeverArchivedRemovesNothing() {
        let plan = ArchiveForget.plan(name: normal, unique: unique, written: nil, wasArchived: false) { _ in true }
        XCTAssertEqual(plan, .nothing)
    }

    func testRecordedNamesSurviveThePropertyListOfUserDefaults() throws {
        let written = [normal: unique]
        let data = try PropertyListSerialization.data(fromPropertyList: written, format: .binary, options: 0)
        let back = try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: String]
        XCTAssertEqual(back, written)
    }
}
