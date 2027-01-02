import Foundation
import SwiftData

/// The one SwiftData container: the app and the Shortcuts action open the same store.
enum AppPersistence {
    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        try ModelContainer(for: DayModel.self, EntryModel.self, SettingsModel.self, VisitModel.self, ChangeModel.self,
                           ExportTemplateModel.self,
                           configurations: ModelConfiguration(isStoredInMemoryOnly: inMemory))
    }

    #if DEBUG
    /// UI tests: the store lives in memory, or, with OTSUKARE_STORE_FILE=<name>, in a file of the temporary
    /// folder, so a test can quit and start the app again and see what was really written.
    static func makeTestContainer() throws -> ModelContainer {
        guard let name = ProcessInfo.processInfo.environment["OTSUKARE_STORE_FILE"] else { return try makeContainer(inMemory: true) }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(name).store")
        return try ModelContainer(for: DayModel.self, EntryModel.self, SettingsModel.self, VisitModel.self, ChangeModel.self,
                                  ExportTemplateModel.self, configurations: ModelConfiguration(url: url))
    }
    #endif

    /// Shared by everything that runs inside the app process, so no second container opens the file.
    @MainActor static let shared = Result { try makeContainer() }
}
