import SwiftUI
import UniformTypeIdentifiers
import OtsukareCore

/// "Daten und Sicherung": the automatic backup with its status first, then the backup file and the import.
struct DataBackupView: View {
    enum FilePurpose { case myTime, restore }

    @Environment(AppStore.self) private var store
    @Environment(AutoBackup.self) private var autoBackup
    @State private var pickFolder = false
    // One picker per purpose: a shared picker lost its purpose because SwiftUI resets the
    // presentation binding before the completion handler runs.
    @State private var pickMyTime = false
    @State private var pickRestore = false
    @State private var pendingImport: MyTimeImport?
    @State private var pendingRestore: Snapshot?
    /// Set when the safety copy before a restore failed: the user decides whether to go on.
    @State private var copyFailure: String?
    @State private var pendingRestoreAfterFailure: Snapshot?
    @State private var safetyCopies: [SafetyCopyEntry] = []
    @State private var backupFile: URL?
    @State private var message: String?

    var body: some View {
        List {
            autoBackupSection
            Section {
                Button { makeBackup() } label: { Label("Sicherung erstellen", systemImage: "externaldrive") }
                if let backupFile {
                    ShareLink(item: backupFile) { Label("\(backupFile.lastPathComponent) teilen", systemImage: "square.and.arrow.up") }
                }
                Button(role: .destructive) { pickRestore = true } label: {
                    Label("Sicherung wiederherstellen", systemImage: "arrow.counterclockwise")
                }
                .accessibilityIdentifier("restoreBackup")
            } header: {
                Text("Datei")
            }
            safetyCopySection
            Section {
                Button { pickMyTime = true } label: { Label("Aus myTime übernehmen", systemImage: "square.and.arrow.down") }
            } header: {
                Text("Import")
            } footer: {
                Text("Liest eine .mytimebackup-Datei. Du siehst vorher eine Zusammenfassung; gleiche Tage werden ersetzt, Gutschriften bleiben erhalten.")
            }
        }
            .onAppear { safetyCopies = SafetyCopyEntry.current() }
            .navigationTitle("Daten und Sicherung")
            .navigationBarTitleDisplayMode(.inline)
            .background {
                // Separate host view: SwiftUI allows only one fileImporter per view.
                Color.clear.fileImporter(isPresented: $pickFolder, allowedContentTypes: [.folder]) { result in
                    switch result {
                    case .success(let url): autoBackup.setFolder(url, snapshot: store.snapshot)
                    case .failure(let error): message = error.localizedDescription
                    }
                }
            }
            .background {
                Color.clear.fileImporter(isPresented: $pickMyTime, allowedContentTypes: [.json, .data, .item]) { result in
                    handle(result, as: .myTime)
                }
            }
            .background {
                Color.clear.fileImporter(isPresented: $pickRestore, allowedContentTypes: [.json, .data, .item]) { result in
                    handle(result, as: .restore)
                }
            }
            .sheet(item: Binding(get: { pendingImport.map(ImportBox.init) }, set: { pendingImport = $0?.value })) { box in
                ImportPreviewView(imported: box.value)
            }
            .alert("Sicherung wiederherstellen?", isPresented: Binding(get: { pendingRestore != nil }, set: { if !$0 { pendingRestore = nil } })) {
                Button("Abbrechen", role: .cancel) {}
                Button("Ersetzen", role: .destructive) {
                    if let snapshot = pendingRestore { restoreWithSafetyCopy(snapshot) }
                }
            } message: {
                Text(restoreMessage(for: pendingRestore))
            }
            .alert("Kopie des aktuellen Stands nicht möglich", isPresented: Binding(get: { copyFailure != nil }, set: { if !$0 { copyFailure = nil; pendingRestoreAfterFailure = nil } })) {
                Button("Abbrechen", role: .cancel) {}
                Button("Ohne Kopie ersetzen", role: .destructive) {
                    if let snapshot = pendingRestoreAfterFailure { store.restore(snapshot) }
                }
            } message: {
                Text("\(copyFailure ?? "")\n\nOhne Kopie lässt sich der jetzige Stand nach dem Ersetzen nicht zurückholen.")
            }
            .alert("Hinweis", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(message ?? "") }
    }

    private var autoBackupSection: some View {
        Section {
            if autoBackup.accessLost {
                Label("Kein Zugriff auf den Sicherungsordner.", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Theme.negativeText)
                Button {
                    pickFolder = true
                } label: {
                    Label("Ordner erneut wählen", systemImage: "folder")
                }
            } else if let folder = autoBackup.folderName {
                LabeledContent("Ordner", value: folder)
                if let last = autoBackup.lastBackup {
                    LabeledContent("Letzte Sicherung", value: last.formatted(date: .abbreviated, time: .shortened))
                        .accessibilityIdentifier("confirmedBackup")
                } else {
                    Text("Noch keine bestätigte Sicherung").foregroundStyle(Theme.secondaryText)
                }
                Button { autoBackup.backup(store.snapshot) } label: {
                    Label("Jetzt sichern", systemImage: "arrow.clockwise.icloud")
                }
                .disabled(autoBackup.isWriting)
                Button { pickFolder = true } label: { Label("Ordner ändern", systemImage: "folder") }
            } else {
                Button { pickFolder = true } label: {
                    Label("Ordner in iCloud Drive wählen", systemImage: "icloud")
                }
                .accessibilityIdentifier("pickBackupFolder")
            }
            if let error = autoBackup.lastError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Theme.negativeText)
                    .font(.footnote)
                    .accessibilityIdentifier("backupError")
            }
            if autoBackup.isEnabled {
                Button("Automatische Sicherung ausschalten", role: .destructive) { autoBackup.disable() }
            }
        } header: {
            Text("Automatische Sicherung")
        } footer: {
            Text("Nach jeder Änderung schreibt Otsukare „Otsukare-Sicherung.json“ und eine Datei pro Tag (30 Tage) in den Ordner. Eine leere App überschreibt nie eine vorhandene Sicherung.")
        }
    }

    private func handle(_ result: Result<URL, Error>, as purpose: FilePurpose) {
        do {
            let url = try result.get()
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            switch purpose {
            case .myTime:
                pendingImport = try MyTimeImporter.parse(data, base: store.settings)
            case .restore:
                pendingRestore = try Snapshot.decode(data)
            }
        } catch is MyTimeImportError {
            message = String(localized: "Die Datei ist kein myTime-Backup.")
        } catch SnapshotError.invalidDay(let date) {
            message = String(localized: "Die Sicherung enthält am \(date.display) unmögliche Werte und wurde nicht eingespielt.")
        } catch SnapshotError.invalidSettings {
            message = String(localized: "Die Einstellungen in der Sicherung enthalten unmögliche Werte. Die Sicherung wurde nicht eingespielt.")
        } catch {
            message = error.localizedDescription
        }
    }

    private var safetyCopySection: some View {
        Section {
            ForEach(safetyCopies) { entry in
                HStack {
                    VStack(alignment: .leading) {
                        Text("Stand vom \(entry.made.formatted(date: .abbreviated, time: .shortened))")
                        Text("Zurückholbar bis \(entry.expiry.display)")
                            .font(.caption).foregroundStyle(Theme.secondaryText)
                    }
                    Spacer()
                    Button("Zurückholen") { load(entry) }
                        .buttonStyle(.bordered)
                }
            }
            if safetyCopies.isEmpty {
                Text("Noch keine Kopie").foregroundStyle(Theme.secondaryText)
            }
        } header: {
            Text("Stand vor einer Wiederherstellung")
        } footer: {
            Text("Vor jedem Wiederherstellen legt Otsukare eine Kopie des jetzigen Stands auf diesem iPhone an und löscht sie nach einiger Zeit wieder. Die automatische Sicherung überschreibt sie nie.")
        }
    }

    /// Names what the restore replaces: period, days and monthly statements now in the app, and what the backup brings.
    private func restoreMessage(for backup: Snapshot?) -> String {
        guard let backup else { return "" }
        let current = RestoreImpact(store.snapshot)
        guard let first = current.firstDate, let last = current.lastDate else {
            return String(localized: "Alle Daten in der App werden durch die Sicherung ersetzt (\(backup.days.count) Tage).")
        }
        var lines = [String(localized: "Aktuell in der App: \(first.display) bis \(last.display), \(current.dayCount) Tage.")]
        if current.statementCount > 0 {
            lines.append(String(localized: "Betroffene Monatsnachweise: \(current.statementCount)."))
        }
        let incoming = RestoreImpact(backup)
        if let from = incoming.firstDate, let to = incoming.lastDate {
            lines.append(String(localized: "Die Sicherung enthält \(from.display) bis \(to.display), \(incoming.dayCount) Tage."))
        } else {
            lines.append(String(localized: "Die Sicherung enthält keine Tage."))
        }
        let until = SafetyCopy.expiry(of: LocalDate.today()).display
        lines.append(String(localized: "Alles Aktuelle wird ersetzt. Vorher legt Otsukare eine Kopie des jetzigen Stands an; du kannst sie bis zum \(until) zurückholen."))
        return lines.joined(separator: "\n")
    }

    /// Writes and verifies a copy of the current state first; when that fails the restore waits for the user's decision.
    private func restoreWithSafetyCopy(_ snapshot: Snapshot) {
        guard BackupRotation.shouldWrite(store.snapshot) else {
            store.restore(snapshot) // nothing to lose: the app is empty
            return
        }
        do {
            try SafetyCopy.write(store.snapshot, to: SafetyCopyEntry.directory)
            store.restore(snapshot)
            safetyCopies = SafetyCopyEntry.current()
        } catch {
            pendingRestoreAfterFailure = snapshot
            copyFailure = error.localizedDescription
        }
    }

    private func load(_ entry: SafetyCopyEntry) {
        do {
            pendingRestore = try Snapshot.decode(Data(contentsOf: entry.url))
        } catch {
            message = String(localized: "Die Kopie lässt sich nicht lesen: \(error.localizedDescription)")
        }
    }

    private func makeBackup() {
        let stamp = LocalDate.today().iso
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Otsukare-Sicherung-\(stamp).json")
        do {
            try store.snapshot.encoded().write(to: url, options: .atomic)
            backupFile = url
        } catch {
            message = error.localizedDescription
        }
    }
}

struct ImportBox: Identifiable {
    let value: MyTimeImport
    let id = UUID()
}

struct ImportPreviewView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let imported: MyTimeImport
    /// Called after a successful import (the first-launch assistant closes itself then).
    var onImported: (() -> Void)? = nil
    @State private var takeSettings = true

    var body: some View {
        let summary = imported.summary
        NavigationStack {
            Form {
                Section("Inhalt") {
                    if let first = summary.firstDate, let last = summary.lastDate {
                        LabeledContent("Zeitraum", value: "\(first.display) – \(last.display)")
                    }
                    LabeledContent("Tage", value: "\(summary.dayCount)")
                    LabeledContent("Einträge", value: "\(summary.entryCount)")
                    LabeledContent("Urlaubstage genommen", value: "\(summary.vacationDaysTaken)")
                }
                Section {
                    LabeledContent("Überstunden", value: HoursFormat.signed(summary.overtimeSeconds))
                    LabeledContent("Resturlaub", value: "\(HoursFormat.days(summary.vacationRemaining)) d")
                } header: {
                    Text("So rechnet myTime")
                } footer: {
                    Text("Diese Werte sollten mit der myTime-App übereinstimmen. Gutschriften kommen erst danach dazu.")
                }
                Section {
                    LabeledContent("Mögliche Gutschriften", value: "\(summary.creditCandidates)")
                    Toggle("Einstellungen übernehmen", isOn: $takeSettings)
                } footer: {
                    Text("Übernimmt Firmenname, Überstunden-Startwert, Urlaubsanspruch, Startwert Urlaub und Wochenplan aus myTime.")
                }
                if !summary.warnings.isEmpty {
                    Section("Hinweise") {
                        ForEach(summary.warnings, id: \.self) { Text($0).font(.caption) }
                    }
                }
            }
            .navigationTitle("myTime-Import")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Importieren") {
                        store.applyImport(imported, takeSettings: takeSettings)
                        store.showToast(String(localized: "\(imported.summary.dayCount) Tage importiert"))
                        onImported?()
                        dismiss()
                    }
                }
            }
        }
    }
}
