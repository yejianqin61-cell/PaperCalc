import Foundation

/// History access coordinated with a separate pending journal. The journal and
/// destination must use distinct files, and callers must route every write and
/// delete through this store (or a coordinator using the same journal).
public final class JournaledHistoryStore: CalculationHistoryAccess, @unchecked Sendable {
    public enum ConfigurationFailure: Error, Equatable { case nonFileURL, overlappingPaths }
    private let journal: PendingHistoryJournal
    private let destination: any CalculationHistoryAccess
    private let recovery: PendingHistoryRecovery

    public init(journal: PendingHistoryJournal, destination: any CalculationHistoryAccess) {
        self.journal = journal
        self.destination = destination
        self.recovery = PendingHistoryRecovery(journal: journal, destination: destination)
    }

    /// Builds the local-file variant after checking its data and lock paths.
    /// The containing directories must remain under the application's control.
    public static func local(historyURL: URL, journalURL: URL) throws -> JournaledHistoryStore {
        guard historyURL.isFileURL, journalURL.isFileURL else { throw ConfigurationFailure.nonFileURL }
        func lockURL(_ url: URL) -> URL {
            url.deletingLastPathComponent().appendingPathComponent(url.lastPathComponent + ".sync-lock")
        }
        let urls = [historyURL, journalURL, lockURL(journalURL), lockURL(journalURL.appendingPathExtension("recovery"))]
        let canonical = urls.map { $0.standardizedFileURL.resolvingSymlinksInPath().path }
        guard Set(canonical).count == canonical.count else { throw ConfigurationFailure.overlappingPaths }
        var existingIDs: Set<String> = []
        for path in canonical where FileManager.default.fileExists(atPath: path) {
            let attributes = try FileManager.default.attributesOfItem(atPath: path)
            if let device = attributes[.systemNumber] as? NSNumber,
               let inode = attributes[.systemFileNumber] as? NSNumber {
                let fileID = "\(device.uint64Value):\(inode.uint64Value)"
                guard existingIDs.insert(fileID).inserted else { throw ConfigurationFailure.overlappingPaths }
            }
        }
        let canonicalHistory = URL(fileURLWithPath: canonical[0])
        let canonicalJournal = URL(fileURLWithPath: canonical[1])
        return JournaledHistoryStore(journal: PendingHistoryJournal(fileURL: canonicalJournal), destination: CalculationHistoryStore(fileURL: canonicalHistory))
    }

    /// Saved entries remain readable while pending deletions are hidden.
    public func load() throws -> [CalculationHistoryEntry] {
        try HistorySyncFileLock.withLock(for: journal.recoveryCoordinationURL) {
            let deleted = Set(try journal.pendingDeletions())
            return try destination.load().filter { !deleted.contains($0.id) }
        }
    }

    public func search(_ query: String) throws -> [CalculationHistoryEntry] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let entries = try load()
        guard !term.isEmpty else { return entries }
        return entries.filter { $0.formulaText.localizedCaseInsensitiveContains(term) || $0.result.localizedCaseInsensitiveContains(term) }
    }

    public func append(_ entry: CalculationHistoryEntry) throws {
        try recovery.stage(.init(entry: entry, answer: entry.result, approximation: entry.approximateValue))
        try recover()
    }

    public func delete(id: UUID) throws { try recovery.delete(id: id) }

    /// Attempts all staged work; a failure leaves remaining work in the journal.
    public func recover() throws {
        while try recovery.replayNext() != nil {}
    }

    public func pendingWriteCount() throws -> Int { try journal.load().count }
    public func pendingDeletionCount() throws -> Int { try journal.pendingDeletions().count }
    public func hasRecordedDeletion(id: UUID) throws -> Bool { try journal.hasDeletion(id: id) }
}
