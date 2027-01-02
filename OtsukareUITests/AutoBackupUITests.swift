import XCTest

/// Automatic backup end to end: an empty app writes nothing, a change produces the files.
final class AutoBackupUITests: XCTestCase {
    private func makeFolders() throws -> (URL, URL) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let first = root.appendingPathComponent("first")
        let second = root.appendingPathComponent("second")
        addTeardownBlock { try FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: first, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: second, withIntermediateDirectories: true)
        return (first, second)
    }

    private func openBackup(_ environment: [String: String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launchEnvironment = environment
        app.launch()
        app.tab("Mehr").tap()
        app.buttons["dataBackup"].tap()
        return app
    }

    func testSwitchWhileWritingDoesNotConfirmFailedFirstBackup() throws {
        let (first, second) = try makeFolders()
        let latest = "Otsukare-Sicherung.json"
        let blocker = second.appendingPathComponent(latest)
        // A directory in place of the file makes only the second write fail.
        try FileManager.default.createDirectory(at: blocker, withIntermediateDirectories: true)
        let app = openBackup([
            "OTSUKARE_RESTORED_AUTO_DAY": "2025-02-03",
            "OTSUKARE_PREVIOUS_BACKUP_FOLDER": first.path,
            "OTSUKARE_BACKUP_FOLDER": second.path,
        ])
        XCTAssertTrue(app.staticTexts["backupError"].waitForExistence(timeout: 10))
        XCTAssertTrue(FileManager.default.fileExists(atPath: first.appendingPathComponent(latest).path))
        XCTAssertFalse(app.staticTexts["confirmedBackup"].exists, "the first folder's write confirmed the second")
        XCTAssertTrue(app.staticTexts["Noch keine bestätigte Sicherung"].exists)

        try FileManager.default.removeItem(at: blocker)
        app.buttons["Jetzt sichern"].tap()
        XCTAssertTrue(app.staticTexts["confirmedBackup"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["backupError"].exists)
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: blocker)) as? [String: Any]
        let days = json?["days"] as? [[String: Any]]
        XCTAssertEqual(days?.first?["date"] as? String, "2025-02-03")
    }

    func testSwitchWithEmptySnapshotDropsPendingBackupForOldFolder() throws {
        let (first, second) = try makeFolders()
        let app = openBackup([
            "OTSUKARE_PREVIOUS_BACKUP_FOLDER": first.path,
            "OTSUKARE_BACKUP_FOLDER": second.path,
        ])
        XCTAssertTrue(app.buttons["Jetzt sichern"].wait(for: \.isEnabled, toEqual: true, timeout: 10))
        XCTAssertTrue(FileManager.default.fileExists(atPath: first.appendingPathComponent("Otsukare-Sicherung.json").path))
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: second.path).isEmpty)
        XCTAssertTrue(app.staticTexts["Noch keine bestätigte Sicherung"].exists)
    }

    func testConfirmationSurvivesRelaunchButNotAChangeOfFolder() throws {
        let (first, second) = try makeFolders()

        var app = openBackup(["OTSUKARE_RESTORED_AUTO_DAY": "2025-02-03", "OTSUKARE_BACKUP_FOLDER": first.path])
        XCTAssertTrue(app.staticTexts["confirmedBackup"].waitForExistence(timeout: 10))
        app.terminate()
        app = openBackup(["OTSUKARE_KEEP_BACKUP_DEFAULTS": "1"])
        XCTAssertTrue(app.staticTexts["confirmedBackup"].waitForExistence(timeout: 5))
        app.terminate()
        app = openBackup(["OTSUKARE_KEEP_BACKUP_DEFAULTS": "1", "OTSUKARE_BACKUP_FOLDER": second.path])
        XCTAssertTrue(app.staticTexts["Noch keine bestätigte Sicherung"].waitForExistence(timeout: 5))
        app.terminate()
        app = openBackup(["OTSUKARE_KEEP_BACKUP_DEFAULTS": "1"])
        XCTAssertTrue(app.staticTexts["Noch keine bestätigte Sicherung"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["confirmedBackup"].exists)
    }

    func testLostBookmarkOffersReselection() {
        let app = openBackup(["OTSUKARE_LOST_BACKUP_ACCESS": "1"])
        XCTAssertTrue(app.buttons["Ordner erneut wählen"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Kein Zugriff auf den Sicherungsordner."].exists)
        XCTAssertFalse(app.staticTexts["confirmedBackup"].exists)
    }

    /// Cleaning old daily files removes plain files only; a folder with such a name (and its content) stays.
    func testCleaningLeavesAFolderWithADailyName() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("otsukare-backup-\(UUID().uuidString)")
        let lookalike = folder.appendingPathComponent("Otsukare-Sicherung-2020-01-01.json", isDirectory: true)
        try FileManager.default.createDirectory(at: lookalike, withIntermediateDirectories: true)
        try Data("mine".utf8).write(to: lookalike.appendingPathComponent("keep.txt"))
        let oldFile = folder.appendingPathComponent("Otsukare-Sicherung-2020-01-02.json")
        try Data("old".utf8).write(to: oldFile)
        defer { try? FileManager.default.removeItem(at: folder) }

        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launchEnvironment = ["OTSUKARE_BACKUP_FOLDER": folder.path]
        app.launch()
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let today = formatter.string(from: Date())
        app.dayRow("\(today)").tap()
        XCTAssertTrue(app.enterDefaultWorkday())
        app.buttons["Sichern"].tap()

        let latest = folder.appendingPathComponent("Otsukare-Sicherung.json")
        let deadline = Date().addingTimeInterval(15)
        while FileManager.default.fileExists(atPath: oldFile.path) && Date() < deadline { usleep(250_000) }
        XCTAssertTrue(FileManager.default.fileExists(atPath: latest.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: oldFile.path), "an old plain daily file is cleaned")
        XCTAssertEqual(try Data(contentsOf: lookalike.appendingPathComponent("keep.txt")), Data("mine".utf8),
                       "the folder with a daily name and its content stay")
    }

    func testChangeWritesBackupFiles() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("otsukare-backup-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launchEnvironment = ["OTSUKARE_BACKUP_FOLDER": folder.path]
        app.launch()

        let latest = folder.appendingPathComponent("Otsukare-Sicherung.json")
        sleep(2)
        XCTAssertFalse(FileManager.default.fileExists(atPath: latest.path), "empty app must not write a backup")

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let today = formatter.string(from: Date())
        app.dayRow("\(today)").tap()
        XCTAssertTrue(app.enterDefaultWorkday())
        app.buttons["Sichern"].tap()

        let deadline = Date().addingTimeInterval(15)
        while !FileManager.default.fileExists(atPath: latest.path) && Date() < deadline { usleep(250_000) }
        XCTAssertTrue(FileManager.default.fileExists(atPath: latest.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("Otsukare-Sicherung-\(today).json").path))

        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: latest)) as? [String: Any]
        let days = json?["days"] as? [[String: Any]]
        XCTAssertEqual(days?.count, 1)
        XCTAssertEqual(days?.first?["date"] as? String, today)

        app.tab("Mehr").tap()
        app.buttons["dataBackup"].tap()
        XCTAssertTrue(app.staticTexts["Letzte Sicherung"].waitForExistence(timeout: 5))
    }
}
