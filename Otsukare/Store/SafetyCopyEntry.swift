import Foundation
import OtsukareCore

/// A safety copy on disk, for the list in "Daten und Sicherung".
struct SafetyCopyEntry: Identifiable {
    let url: URL
    let made: Date
    let expiry: LocalDate
    var id: URL { url }

    /// Own folder in Application Support: not the backup folder, so the automatic backup cannot overwrite it.
    static var directory: URL {
        // UI tests force a write failure: a folder below a file can never be created.
        let info = ProcessInfo.processInfo
        if info.arguments.contains("-uiTesting"), info.environment["OTSUKARE_FAIL_SAFETY_COPY"] == "1" {
            return URL(fileURLWithPath: "/dev/null/SafetyCopies", isDirectory: true)
        }
        return URL.applicationSupportDirectory.appendingPathComponent("SafetyCopies", isDirectory: true)
    }

    /// Valid copies, newest first; expired ones are deleted on the way.
    static func current() -> [SafetyCopyEntry] {
        SafetyCopy.prune(in: directory, today: .today()).compactMap { url in
            guard let day = SafetyCopy.day(ofName: url.lastPathComponent) else { return nil }
            let made = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date()
            return SafetyCopyEntry(url: url, made: made, expiry: SafetyCopy.expiry(of: day))
        }
    }
}
