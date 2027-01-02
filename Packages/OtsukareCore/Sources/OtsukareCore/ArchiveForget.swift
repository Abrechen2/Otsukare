/// What to remove from the backup folder when an archived statement is withdrawn. Only a file that
/// is known to be this statement's own goes; a guess from the names on disk could hit another
/// device's file that holds the normal name.
public enum ArchiveForget: Equatable, Sendable {
    /// Remove this file of the archive folder.
    case remove(String)
    /// The statement was archived before the written name was recorded and its unique copy is not
    /// there; the file under the normal name cannot be proved to be ours, so it stays.
    case keep(String)
    /// Never archived (or nothing recorded and nothing found): nothing to remove.
    case nothing

    /// - Parameters:
    ///   - name: the normal file name of the statement.
    ///   - unique: its unique name (revision and creation minute).
    ///   - written: the file name recorded when the PDF was archived, if any.
    ///   - wasArchived: whether the statement counts as archived.
    ///   - exists: whether a file of that name is in the archive folder now.
    public static func plan(name: String, unique: String, written: String?, wasArchived: Bool,
                            exists: (String) -> Bool) -> ArchiveForget {
        guard wasArchived else { return .nothing }
        if let written { return .remove(written) }
        // Recorded before the written name was kept: the unique name belongs to this statement alone.
        if exists(unique) { return .remove(unique) }
        return .keep(name)
    }
}
