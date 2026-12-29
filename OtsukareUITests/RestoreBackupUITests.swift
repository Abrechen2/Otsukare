import XCTest

/// Restoring through the real document picker. The host puts `Otsukare-Test-Sicherung.json` into
/// "On My iPhone" of the simulator first (see README); runs only with OTSUKARE_RESTORE_TEST=1.
final class RestoreBackupUITests: XCTestCase {
    func testRestoreFromDocumentPicker() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["OTSUKARE_RESTORE_TEST"] == "1")
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launch()

        app.tab("Mehr").tap()
        app.buttons["dataBackup"].tap()
        let restore = app.buttons["restoreBackup"]
        for _ in 0..<4 where !restore.isHittable { app.swipeUp() }
        restore.tap()

        // Document picker: Browse → On My iPhone → the file.
        let browse = app.buttons.matching(NSPredicate(format: "label == 'Durchsuchen' OR label == 'Browse'")).firstMatch
        if browse.waitForExistence(timeout: 5) { browse.tap() }
        let onDevice = app.descendants(matching: .any).matching(NSPredicate(
            format: "label == 'Auf meinem iPhone' OR label == 'On My iPhone'")).firstMatch
        if onDevice.waitForExistence(timeout: 5) { onDevice.tap() }
        let file = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Otsukare-Test-Sicherung'")).firstMatch
        XCTAssertTrue(file.waitForExistence(timeout: 10), "test file not visible in the picker")
        file.tap()

        let replace = app.buttons["Ersetzen"]
        XCTAssertTrue(replace.waitForExistence(timeout: 5), "nothing happened after choosing the file")
        replace.tap()

        app.tab("Urlaub").tap()
        // The history is a lazy list, oldest entries last: scroll until the restored one is rendered.
        let restored = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Testurlaub'")).firstMatch
        for _ in 0..<6 where !restored.exists { app.swipeUp() }
        XCTAssertTrue(restored.waitForExistence(timeout: 5), "restored data not shown")
    }

    /// With data in the app, a restore names what it replaces, writes a copy of the current state first
    /// and the copy brings that state back. Same host setup as above, plus demo data in the app.
    func testRestoreKeepsACopyThatBringsTheOldStateBack() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["OTSUKARE_RESTORE_TEST"] == "1")
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(de)", "-AppleLocale", "de_DE"]
        app.launchEnvironment = ["OTSUKARE_DEMO": "1"]
        app.launch()

        app.tab("Mehr").tap()
        app.buttons["dataBackup"].tap()
        let restore = app.buttons["restoreBackup"]
        for _ in 0..<4 where !restore.isHittable { app.swipeUp() }
        restore.tap()
        let browse = app.buttons.matching(NSPredicate(format: "label == 'Durchsuchen' OR label == 'Browse'")).firstMatch
        if browse.waitForExistence(timeout: 5) { browse.tap() }
        let onDevice = app.descendants(matching: .any).matching(NSPredicate(
            format: "label == 'Auf meinem iPhone' OR label == 'On My iPhone'")).firstMatch
        if onDevice.waitForExistence(timeout: 5) { onDevice.tap() }
        let file = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Otsukare-Test-Sicherung'")).firstMatch
        XCTAssertTrue(file.waitForExistence(timeout: 10), "test file not visible in the picker")
        file.tap()

        // The dialog names the current period and days and where the copy can be fetched from.
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        XCTAssertTrue(alert.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Aktuell in der App'")).firstMatch.exists)
        XCTAssertTrue(alert.staticTexts.matching(NSPredicate(format: "label CONTAINS 'zurückholen'")).firstMatch.exists)
        alert.buttons["Ersetzen"].tap()

        // The copy is listed.
        let bringBack = app.buttons["Zurückholen"].firstMatch
        for _ in 0..<4 where !bringBack.exists { app.swipeUp() }
        XCTAssertTrue(bringBack.waitForExistence(timeout: 5), "no safety copy listed after the restore")

        // Bring it back: the demo state returns.
        bringBack.tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5))
        app.alerts.firstMatch.buttons["Ersetzen"].tap()
        app.tab("Urlaub").tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Gardasee'")).firstMatch
            .waitForExistence(timeout: 5), "the state before the restore did not come back")
    }
}
