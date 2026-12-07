import Foundation

/// A nil revision means the remote object does not exist and records is empty.
/// A complete snapshot contains at most one record per identifier.
public struct HistorySyncCASSnapshot: Sendable {
    public let revision: String?
    public let records: [HistorySyncRecord]
    public init(revision: String?, records: [HistorySyncRecord]) {
        self.revision = revision
        self.records = records
    }
}

/// Reads must return a complete, linearizable snapshot. Implementations must
/// provide an atomic conditional write. A successful write must change the
/// revision to a value never reused for a different state.
/// Errors or cancellation may occur after the write committed.
public protocol HistorySyncCASBackend: Sendable {
    func read() async throws -> HistorySyncCASSnapshot
    func compareAndSwap(expectedRevision: String?, records: [HistorySyncRecord]) async throws -> Bool
}

/// Merges a bounded snapshot using optimistic concurrency control. Returned
/// records describe the remote state at the successful read or write instant.
public struct HistorySyncCASTransport: HistorySyncTransport {
    public enum Failure: Error, Equatable { case invalidConfiguration, invalidRemoteSnapshot, capacityExceeded, conflictLimit }
    private let backend: any HistorySyncCASBackend
    private let maxAttempts: Int
    private let maxRecords: Int
    private let maxJSONBytes: Int

    public init(backend: any HistorySyncCASBackend, maxAttempts: Int = 4, maxRecords: Int = 2000, maxJSONBytes: Int = 1_000_000) throws {
        guard (1...16).contains(maxAttempts), (1...10_000).contains(maxRecords), (1...10_000_000).contains(maxJSONBytes) else { throw Failure.invalidConfiguration }
        self.backend = backend
        self.maxAttempts = maxAttempts
        self.maxRecords = maxRecords
        self.maxJSONBytes = maxJSONBytes
    }

    public func exchange(_ records: [HistorySyncRecord]) async throws -> [HistorySyncRecord] {
        try checkCapacity(records)
        let incoming = try HistorySyncMerge.merge([], records)
        for _ in 0..<maxAttempts {
            try Task<Never, Never>.checkCancellation()
            let snapshot = try await backend.read()
            try Task<Never, Never>.checkCancellation()
            guard snapshot.revision.map({ !$0.isEmpty && $0.utf8.count <= 256 }) ?? snapshot.records.isEmpty else { throw Failure.invalidRemoteSnapshot }
            try checkCapacity(snapshot.records)
            guard Set(snapshot.records.map(\.id)).count == snapshot.records.count else { throw Failure.invalidRemoteSnapshot }
            let remote = try HistorySyncMerge.merge([], snapshot.records)
            let merged = try HistorySyncMerge.merge(remote, incoming)
            try checkCapacity(merged)
            if merged == remote { return remote }
            let saved = try await backend.compareAndSwap(expectedRevision: snapshot.revision, records: merged)
            try Task<Never, Never>.checkCancellation()
            if saved { return merged }
        }
        throw Failure.conflictLimit
    }

    private func checkCapacity(_ records: [HistorySyncRecord]) throws {
        guard records.count <= maxRecords else { throw Failure.capacityExceeded }
        guard try JSONEncoder().encode(records).count <= maxJSONBytes else { throw Failure.capacityExceeded }
    }
}
