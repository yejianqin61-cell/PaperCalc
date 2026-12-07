import Foundation

/// History access coordinated with a separate pending journal. The journal and
/// destination must use distinct files, and callers must route every write and
/// delete through this store (or a coordinator using the same journal).
public final class JournaledHistoryStore: CalculationHistoryAccess, @unchecked Sendable {
    private let journal: PendingHistoryJournal
    private let destination: any CalculationHistoryAccess
    private let recovery: PendingHistoryRecovery

    public init(journal: PendingHistoryJournal, destination: any CalculationHistoryAccess) {
        self.journal = journal
        self.destination = destination
        self.recovery = PendingHistoryRecovery(journal: journal, destination: destination)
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
}
