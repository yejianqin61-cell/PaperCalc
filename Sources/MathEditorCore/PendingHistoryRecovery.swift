import Foundation

/// Coordinates staging and ordered replay for callers sharing this journal.
/// The destination must support idempotent append by ID. All writers and
/// deletions must be quiesced while recovery is in progress; coordinating
/// deletes across the journal and destination is not provided here.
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

    /// Returns the confirmed item, or nil when no staged items remain.
    /// An error leaves the item staged, even when the destination may have
    /// committed it before reporting failure.
    @discardableResult
    public func replayNext() throws -> PendingHistoryJournal.Item? {
        try HistorySyncFileLock.withLock(for: journal.recoveryCoordinationURL) {
            guard let item = try journal.load().first else { return nil }
            try destination.append(item.entry)
            try journal.remove(id: item.entry.id)
            return item
        }
    }
}
