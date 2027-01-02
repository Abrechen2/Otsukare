import Foundation
import Observation
import OtsukareCore
import UIKit

/// Writes the full snapshot into a folder the owner picked once (e.g. iCloud Drive/Otsukare):
/// `Otsukare-Sicherung.json` plus one file per day, 30 days kept. The folder is remembered as a
/// security-scoped bookmark; failures are shown in the UI, never swallowed. Monthly statements of
/// the documentation mode go to `Nachweise/` in the same folder and are never rotated or deleted.
@MainActor
@Observable
final class AutoBackup {
    private(set) var folderName: String?
    private(set) var accessLost = false
    private(set) var lastBackup: Date?
    private(set) var lastError: String?
    private(set) var isWriting = false
    /// Statement files written to `Nachweise/` (remembered across launches).
    private(set) var archivedNames: Set<String>
    private var writtenNames: [String: String]
    /// Statements withdrawn while their PDF was still being written: the file is removed when the write ends.
    private var withdrawnWhileWriting: Set<String> = []
    /// Why a statement file could not be written, by file name.
    private(set) var archiveErrors: [String: String] = [:]
    @ObservationIgnored private var archiving: Set<String> = []

    @ObservationIgnored private let defaults: UserDefaults
    /// A new selection invalidates outstanding results even if the same folder is picked again.
    @ObservationIgnored private var selection = UUID()
    /// Newest snapshot that arrived while a write was running; written right after it.
    @ObservationIgnored private var pending: Snapshot?
    private static let bookmarkKey = "autoBackup.bookmark"
    // The old "autoBackup.last" date could belong to any previously selected folder.
    private static let lastBackupKey = "autoBackup.confirmedInFolder"
    private static let archivedKey = "autoBackup.archived"
    /// Statement file name → the file that was really written for it (its normal or its unique name).
    private static let writtenKey = "autoBackup.archivedAs"
    nonisolated static let archiveFolder = "Nachweise"
    /// File name start of statements archived up to 1.0.3.
    nonisolated private static let formerStatementPrefix = "Toki-Nachweis-"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // Statements archived before the rename count as archived, so they are not written twice.
        archivedNames = Set((defaults.stringArray(forKey: Self.archivedKey) ?? []).map {
            $0.replacingOccurrences(of: Self.formerStatementPrefix, with: "Otsukare-Nachweis-")
        })
        writtenNames = defaults.dictionary(forKey: Self.writtenKey) as? [String: String] ?? [:]
        guard isEnabled else { return }
        do {
            let folder = try resolveFolder()
            guard folder.startAccessingSecurityScopedResource() else {
                accessLost = true
                return
            }
            defer { folder.stopAccessingSecurityScopedResource() }
            folderName = folder.lastPathComponent
            lastBackup = defaults.object(forKey: Self.lastBackupKey) as? Date
        } catch {
            accessLost = true
        }
    }

    var isEnabled: Bool { defaults.data(forKey: Self.bookmarkKey) != nil }

    /// Remembers the folder picked in the document picker and writes a first backup. Statements
    /// archived in an earlier folder are written into the new one too (an identical file there
    /// counts as written, so nothing is duplicated).
    func setFolder(_ url: URL, snapshot: Snapshot) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            let bookmark = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
            resetSelection()
            defaults.set(bookmark, forKey: Self.bookmarkKey)
            folderName = url.lastPathComponent
        } catch {
            lastError = String(localized: "Ordner kann nicht gemerkt werden: \(error.localizedDescription)")
            return
        }
        backup(snapshot)
        archiveMissing(snapshot.settings)
    }

    /// Switches the automatic backup off. Statements already written to the old folder stay recorded as
    /// archived (the files are still there); choosing a folder again resets that record.
    func disable() {
        let archived = archivedNames, written = writtenNames
        resetSelection()
        archivedNames = archived
        writtenNames = written
        defaults.set(archived.sorted(), forKey: Self.archivedKey)
        defaults.set(written, forKey: Self.writtenKey)
        defaults.removeObject(forKey: Self.bookmarkKey)
        folderName = nil
    }

    private func resetSelection() {
        selection = UUID()
        pending = nil
        lastBackup = nil
        defaults.removeObject(forKey: Self.lastBackupKey)
        lastError = nil
        accessLost = false
        archiving = []
        withdrawnWhileWriting = []
        archiveErrors = [:]
        archivedNames = []
        writtenNames = [:]
        defaults.removeObject(forKey: Self.archivedKey)
        defaults.removeObject(forKey: Self.writtenKey)
    }

    /// Writes latest + today's file and removes daily files older than 30 days.
    func backup(_ snapshot: Snapshot) {
        guard isEnabled, BackupRotation.shouldWrite(snapshot) else { return }
        guard !isWriting else {
            pending = snapshot
            return
        }
        let folder: URL
        let data: Data
        do {
            folder = try resolveFolder()
        } catch {
            accessLost = true
            lastError = nil
            return
        }
        do {
            data = try snapshot.encoded()
        } catch {
            lastError = error.localizedDescription
            return
        }
        isWriting = true
        let selection = self.selection
        let today = LocalDate.today()
        // Lets the write finish when the app is just being sent to the background.
        let backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "Otsukare backup")
        Task.detached(priority: .utility) {
            let result = Result { try Self.write(data, to: folder, today: today) }
            await MainActor.run {
                self.isWriting = false
                UIApplication.shared.endBackgroundTask(backgroundTask)
                // Keep writes serial across a switch, but always give the new folder its turn.
                defer {
                    if let next = self.pending {
                        self.pending = nil
                        self.backup(next)
                    }
                }
                guard selection == self.selection else { return }
                switch result {
                case .success:
                    self.accessLost = false
                    self.folderName = folder.lastPathComponent
                    let now = Date()
                    self.lastBackup = now
                    self.lastError = nil
                    self.defaults.set(now, forKey: Self.lastBackupKey)
                case .failure(let error):
                    if Self.isAccessError(error) {
                        self.accessLost = true
                        self.lastError = nil
                    } else {
                        self.lastError = error.localizedDescription
                    }
                }
            }
        }
    }

    private static func isAccessError(_ error: Error) -> Bool {
        guard let error = error as? CocoaError else { return false }
        return [.fileReadNoPermission, .fileWriteNoPermission, .fileNoSuchFile, .fileReadNoSuchFile].contains(error.code)
    }

    // MARK: Statement archive

    /// Writes the PDF of `statement` to `Nachweise/` unless it is there already or archiving is off
    /// for it. Without a folder nothing is written; `archiveWarning` then says so.
    func archive(_ statement: MonthStatement, pdf: Data) {
        let name = statement.fileName(extension: "pdf")
        let fallback = statement.uniqueFileName(extension: "pdf")
        guard statement.rules.archiveStatements, isEnabled, !archivedNames.contains(name), !archiving.contains(name)
        else { return }
        let folder: URL
        do {
            folder = try resolveFolder()
        } catch {
            accessLost = true
            archiveErrors[name] = error.localizedDescription
            return
        }
        let selection = self.selection
        archiving.insert(name)
        let backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "Otsukare statement")
        Task.detached(priority: .utility) {
            let result = Result { try Self.writeStatement(pdf, name: name, fallback: fallback, to: folder) }
            await MainActor.run {
                UIApplication.shared.endBackgroundTask(backgroundTask)
                guard selection == self.selection else { return }
                self.archiving.remove(name)
                switch result {
                case .success(let written) where self.withdrawnWhileWriting.remove(name) != nil:
                    // Withdrawn meanwhile: the file this write made goes, and the name stays unrecorded.
                    Task.detached(priority: .utility) {
                        let access = folder.startAccessingSecurityScopedResource()
                        defer { if access { folder.stopAccessingSecurityScopedResource() } }
                        try? FileManager.default.removeItem(
                            at: folder.appendingPathComponent(Self.archiveFolder).appendingPathComponent(written))
                    }
                case .success(let written):
                    self.archivedNames.insert(name)
                    self.writtenNames[name] = written
                    self.archiveErrors[name] = nil
                    self.defaults.set(self.archivedNames.sorted(), forKey: Self.archivedKey)
                    self.defaults.set(self.writtenNames, forKey: Self.writtenKey)
                case .failure(let error):
                    self.withdrawnWhileWriting.remove(name)
                    self.archiveErrors[name] = error.localizedDescription
                }
            }
        }
    }

    /// A withdrawn version leaves the archive too, and its name is free for the next version of that month.
    /// Only the file recorded when the PDF was archived goes, never a file picked by its name: another device's
    /// PDF may hold the normal name. Returns the file that stays because it cannot be proved to be this
    /// statement's (archived before the written name was recorded).
    @discardableResult
    func forget(_ statement: MonthStatement) -> String? {
        let name = statement.fileName(extension: "pdf")
        let unique = statement.uniqueFileName(extension: "pdf")
        let wasArchived = archivedNames.contains(name), written = writtenNames[name]
        if archiving.contains(name) { withdrawnWhileWriting.insert(name) }
        archivedNames.remove(name)
        writtenNames[name] = nil
        archiveErrors[name] = nil
        defaults.set(archivedNames.sorted(), forKey: Self.archivedKey)
        defaults.set(writtenNames, forKey: Self.writtenKey)
        guard wasArchived, isEnabled, let folder = try? resolveFolder() else { return nil }
        let access = folder.startAccessingSecurityScopedResource()
        defer { if access { folder.stopAccessingSecurityScopedResource() } }
        let archive = folder.appendingPathComponent(Self.archiveFolder)
        let plan = ArchiveForget.plan(name: name, unique: unique, written: written, wasArchived: wasArchived) {
            FileManager.default.fileExists(atPath: archive.appendingPathComponent($0).path)
        }
        switch plan {
        case .remove(let file):
            Task.detached(priority: .utility) {
                let access = folder.startAccessingSecurityScopedResource()
                defer { if access { folder.stopAccessingSecurityScopedResource() } }
                try? FileManager.default.removeItem(at: archive.appendingPathComponent(file))
            }
            return nil
        case .keep(let file): return file
        case .nothing: return nil
        }
    }

    /// Archives every stored revision that is not in the folder yet, e.g. after a folder was chosen.
    func archiveMissing(_ settings: Settings) {
        guard isEnabled else { return }
        for statement in settings.statements where statement.rules.archiveStatements
            && !archivedNames.contains(statement.fileName(extension: "pdf")) {
            archive(statement, pdf: StatementPDFExporter.render(statement, settings: settings))
        }
    }

    /// Shown on the close screen while `statement` is not in the backup folder; nil once it is, while
    /// it is being written, or when archiving is off for it.
    func archiveWarning(for statement: MonthStatement) -> String? {
        let name = statement.fileName(extension: "pdf")
        guard statement.rules.archiveStatements, !archivedNames.contains(name), !archiving.contains(name) else { return nil }
        let reason = !isEnabled ? String(localized: "kein Sicherungsordner gewählt (Mehr → Daten und Sicherung)")
            : archiveErrors[name] ?? String(localized: "noch nicht geschrieben")
        return String(localized: "Nicht im Sicherungsordner abgelegt: \(reason). Die Version bleibt in Otsukare gespeichert.")
    }

    /// Never replaces a file. When `name` is taken by a different file (another device, a restore),
    /// the PDF goes under `fallback`, which adds the creation time; an existing fallback file or
    /// identical content counts as written.
    /// Returns the name of the file that now holds the PDF.
    nonisolated private static func writeStatement(_ data: Data, name: String, fallback: String, to folder: URL) throws -> String {
        guard folder.startAccessingSecurityScopedResource() else {
            throw CocoaError(.fileReadNoPermission)
        }
        defer { folder.stopAccessingSecurityScopedResource() }
        let directory = folder.appendingPathComponent(archiveFolder, isDirectory: true)
        var isDirectory: ObjCBool = false
        if FileManager.default.fileExists(atPath: directory.path, isDirectory: &isDirectory), !isDirectory.boolValue {
            throw CocoaError(.fileWriteFileExists, userInfo: [NSFilePathErrorKey: directory.path])
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var target = directory.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: target.path) {
            if FileManager.default.contents(atPath: target.path) == data { return name }
            target = directory.appendingPathComponent(fallback)
            // Revision and creation minute identify the statement: this one is archived already.
            if FileManager.default.fileExists(atPath: target.path) { return fallback }
        }
        var coordinationError: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: target, options: [], error: &coordinationError) { url in
            do { try data.write(to: url, options: .withoutOverwriting) } catch { writeError = error }
        }
        if let error = coordinationError ?? writeError { throw error }
        return target.lastPathComponent
    }

    private func resolveFolder() throws -> URL {
        guard let bookmark = defaults.data(forKey: Self.bookmarkKey) else {
            throw CocoaError(.fileNoSuchFile)
        }
        var stale = false
        let url = try URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale)
        if stale {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            if let fresh = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
                defaults.set(fresh, forKey: Self.bookmarkKey)
            }
        }
        return url
    }

    nonisolated private static func write(_ data: Data, to folder: URL, today: LocalDate) throws {
        guard folder.startAccessingSecurityScopedResource() else {
            throw CocoaError(.fileReadNoPermission)
        }
        defer { folder.stopAccessingSecurityScopedResource() }
        let coordinator = NSFileCoordinator()
        for name in [BackupRotation.latestName, BackupRotation.dailyName(today)] {
            var coordinationError: NSError?
            var writeError: Error?
            coordinator.coordinate(writingItemAt: folder.appendingPathComponent(name), options: .forReplacing,
                                   error: &coordinationError) { url in
                do { try data.write(to: url, options: .atomic) } catch { writeError = error }
            }
            if let error = coordinationError ?? writeError { throw error }
        }
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        for name in BackupRotation.namesToDelete(existing: names, today: today) {
            // Only plain files: a folder that happens to carry a daily name is somebody's data.
            let values = try? folder.appendingPathComponent(name).resourceValues(forKeys: [.isRegularFileKey])
            guard values?.isRegularFile == true else { continue }
            var coordinationError: NSError?
            coordinator.coordinate(writingItemAt: folder.appendingPathComponent(name), options: .forDeleting,
                                   error: &coordinationError) { url in
                try? FileManager.default.removeItem(at: url) // a leftover old file is harmless
            }
        }
    }
}
