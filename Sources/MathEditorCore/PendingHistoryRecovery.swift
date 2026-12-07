import Foundation

/// Coordinates staging and ordered replay for callers sharing this journal.
/// The destination must support idempotent append and delete by ID. All writes
/// and deletes must use this coordinator; arbitrary external writers are not coordinated.
public final class PendingHistoryRecovery: @unchecked Sendable {
    private let journal: PendingHistoryJournal
    private let destination: any CalculationHistoryAccess

    public init(journal: PendingHistoryJournal, destination: any CalculationHistoryAccess) {
        self.journal = journal
        self.destination = destination
    }

    public func stage(_ item: PendingHistoryJournal.Item) throws {
        try HistorySyncFileLock.withLock(for: journal.recoveryCoordinationURL) {
            try journal.enqueue(item)
        }
    }

    /// Records the deletion before applying it, so interrupted retries do not
    /// resurrect a previously staged write.
    public func delete(id: UUID) throws {
        try HistorySyncFileLock.withLock(for: journal.recoveryCoordinationURL) {
            try journal.stageDeletion(id: id)
            try destination.delete(id: id)
            try journal.confirmDeletion(id: id)
        }
    }

    /// Returns the confirmed item, or nil when no staged items remain.
    /// An error leaves the item staged, even when the destination may have
    /// committed it before reporting failure.
    @discardableResult
    public func replayNext() throws -> PendingHistoryJournal.Item? {
        try HistorySyncFileLock.withLock(for: journal.recoveryCoordinationURL) {
            for id in try journal.pendingDeletions() {
                try destination.delete(id: id)
                try journal.confirmDeletion(id: id)
            }
            guard let item = try journal.load().first else { return nil }
            try destination.append(item.entry)
            try journal.remove(id: item.entry.id)
            return item
        }
    }
}
