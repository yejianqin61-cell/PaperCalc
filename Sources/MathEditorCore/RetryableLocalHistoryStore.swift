import Foundation

/// Reattempts safe local configuration after transient startup failures.
public final class RetryableLocalHistoryStore: RecoverableHistoryAccess, @unchecked Sendable {
    private let historyURL: URL
    private let journalURL: URL
    private let lock = NSLock()
    private var configured: JournaledHistoryStore?

    public init(historyURL: URL, journalURL: URL) {
        self.historyURL = historyURL
        self.journalURL = journalURL
    }

    private func store() throws -> JournaledHistoryStore {
        try lock.withLock {
            if let configured { return configured }
            let store = try JournaledHistoryStore.local(historyURL: historyURL, journalURL: journalURL)
            configured = store
            return store
        }
    }

    public func load() throws -> [CalculationHistoryEntry] { try store().load() }
    public func search(_ query: String) throws -> [CalculationHistoryEntry] { try store().search(query) }
    public func append(_ entry: CalculationHistoryEntry) throws { try store().append(entry) }
    public func delete(id: UUID) throws { try store().delete(id: id) }
    public func recover() throws { try store().recover() }
    public func hasRecordedDeletion(id: UUID) throws -> Bool { try store().hasRecordedDeletion(id: id) }
}
