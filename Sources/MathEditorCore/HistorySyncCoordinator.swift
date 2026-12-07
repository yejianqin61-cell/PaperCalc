import Foundation

/// The transport must atomically merge, not replace, its records and return a
/// complete authoritative snapshot with at most one record per ID. Repeating an exchange must be safe even
/// if an earlier call committed remotely but returned an error or cancellation.
public protocol HistorySyncTransport: Sendable {
    func exchange(_ records: [HistorySyncRecord]) async throws -> [HistorySyncRecord]
}

public actor HistorySyncCoordinator {
    public enum Failure: Error, Equatable { case alreadySyncing, incompleteAcknowledgement, duplicateRemoteIdentifier }
    public struct Result: Equatable, Sendable {
        /// Whether local records differed from the response at the final check.
        /// A caller must also schedule synchronization for any later edits.
        public let needsAnotherSync: Bool
    }
    private let store: HistorySyncReplicaStore
    private let transport: any HistorySyncTransport
    private var syncing = false

    public init(store: HistorySyncReplicaStore, transport: any HistorySyncTransport) {
        self.store = store
        self.transport = transport
    }

    public func synchronize() async throws -> Result {
        guard !syncing else { throw Failure.alreadySyncing }
        syncing = true
        defer { syncing = false }
        try Task<Never, Never>.checkCancellation()
        let sent = try store.snapshot()
        let response = try await transport.exchange(sent)
        try Task<Never, Never>.checkCancellation()
        guard Set(response.map(\.id)).count == response.count else { throw Failure.duplicateRemoteIdentifier }
        let remote = try HistorySyncMerge.merge([], response)
        let acknowledged = try HistorySyncMerge.merge(sent, remote)
        guard acknowledged == remote else { throw Failure.incompleteAcknowledgement }
        try store.merge(remote)
        let current = try store.snapshot()
        return Result(needsAnotherSync: current != remote)
    }
}
