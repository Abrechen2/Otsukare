import Foundation

/// What a restore would replace, for the confirmation dialog.
public struct RestoreImpact: Hashable, Sendable {
    public var firstDate: LocalDate?
    public var lastDate: LocalDate?
    public var dayCount: Int
    /// Monthly statements of the documentation mode that live in the data.
    public var statementCount: Int

    public init(_ snapshot: Snapshot) {
        let dates = snapshot.days.map(\.date)
        firstDate = dates.min()
        lastDate = dates.max()
        dayCount = snapshot.days.count
        statementCount = snapshot.settings.statements.count
    }
}

public enum SafetyCopyError: Error, Equatable {
    /// The file was written but does not read back as the same data.
    case verificationFailed
}

/// A separate, verified copy of the data written right before a restore replaces it. It lives in
/// a local folder of its own, so the automatic backup never overwrites it, and it expires.
public enum SafetyCopy {
    /// Whether a restore would replace anything: days, recorded changes, or settings that differ from a
    /// fresh install (jobs, vacation anchors, statements, the documentation mode). Days alone are not
    /// enough; an app with settings but no days loses them too.
    public static func hasContent(_ snapshot: Snapshot) -> Bool {
        !snapshot.days.isEmpty || !snapshot.changes.isEmpty || snapshot.settings != .default
    }

    /// Days a copy is kept; an expired copy is deleted the next time copies are written or listed.
    public static let keepDays = 30
    private static let prefix = "Otsukare-Vor-Wiederherstellung-"

    /// One file per restore; the time keeps two restores on one day apart.
    public static func name(at date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        return String(format: "\(prefix)%04d-%02d-%02d-%02d%02d%02d.json",
                      c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0, c.second ?? 0)
    }

    /// The day a copy was made, from its file name; nil for any other file.
    public static func day(ofName name: String) -> LocalDate? {
        guard name.hasPrefix(prefix), name.hasSuffix(".json") else { return nil }
        let stamp = name.dropFirst(prefix.count).dropLast(".json".count)
        guard stamp.count == 17 else { return nil }
        return LocalDate(iso: String(stamp.prefix(10)))
    }

    /// The first day a copy made on `made` is gone.
    public static func expiry(of made: LocalDate) -> LocalDate { made.adding(days: keepDays) }

    /// Copies whose expiry day has come; other files are never touched.
    public static func namesToDelete(existing: [String], today: LocalDate) -> [String] {
        existing.filter { name in day(ofName: name).map { expiry(of: $0) <= today } ?? false }.sorted()
    }

    /// Writes the copy and reads it back. Throws when it cannot be written or does not match, so the
    /// caller can stop the restore.
    @discardableResult
    public static func write(_ snapshot: Snapshot, to directory: URL, at date: Date = Date()) throws -> URL {
        let fm = FileManager.default
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(name(at: date))
        let data = try snapshot.encoded()
        #if os(iOS)
        // The copy holds the same personal data as the app: readable only while the phone is unlocked.
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        #else
        try data.write(to: url, options: .atomic)
        #endif
        do {
            let readBack = try Snapshot.decode(Data(contentsOf: url))
            guard try readBack.encoded() == data else { throw SafetyCopyError.verificationFailed }
        } catch {
            try? fm.removeItem(at: url)
            throw error
        }
        return url
    }

    /// Deletes expired copies (a file that cannot be deleted is retried at the next call) and
    /// returns the copies still valid, newest first.
    public static func prune(in directory: URL, today: LocalDate) -> [URL] {
        let fm = FileManager.default
        let names = (try? fm.contentsOfDirectory(atPath: directory.path)) ?? []
        let expired = Set(namesToDelete(existing: names, today: today))
        for name in expired { try? fm.removeItem(at: directory.appendingPathComponent(name)) }
        return names.filter { day(ofName: $0) != nil && !expired.contains($0) }
            .sorted(by: >).map { directory.appendingPathComponent($0) }
    }
}
