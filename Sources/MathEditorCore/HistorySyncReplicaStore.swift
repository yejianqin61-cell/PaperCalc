import Foundation

/// Local sync metadata only; the caller supplies and retains a stable device ID.
/// Access is serialized within this process, not across processes.
public final class HistorySyncReplicaStore: @unchecked Sendable {
    public enum Failure: Error, Equatable { case unsupportedVersion(Int), deviceMismatch, duplicateIdentifier, counterOverflow }
    private struct Header: Decodable { let version: Int }
    private struct Archive: Codable {
        let version: Int
        let deviceID: UUID
        let records: [HistorySyncRecord]
    }
    private static let lock = NSLock()
    private let fileURL: URL
    private let deviceID: UUID

    public init(fileURL: URL, deviceID: UUID) {
        self.fileURL = fileURL
        self.deviceID = deviceID
    }

    public func snapshot() throws -> [HistorySyncRecord] {
        try Self.lock.withLock { try loadUnlocked() }
    }

    /// Repeating the same save is a no-op; edits advance past observed versions.
    public func upsert(_ entry: CalculationHistoryEntry) throws {
        try change(id: entry.id, entry: entry)
    }

    /// Deletes are retained as tombstones, including for IDs not currently known.
    public func delete(id: UUID) throws {
        try change(id: id, entry: nil)
    }

    public func merge(_ remote: [HistorySyncRecord]) throws {
        try Self.lock.withLock {
            let current = try loadUnlocked()
            let merged = try HistorySyncMerge.merge(current, remote)
            guard merged != current else { return }
            try saveUnlocked(merged)
        }
    }

    private func change(id: UUID, entry: CalculationHistoryEntry?) throws {
        try Self.lock.withLock {
            let current = try loadUnlocked()
            let previous = current.first { $0.id == id }
            if let previous, previous.entry == entry { return }
            let oldCounter = previous?.version.counter ?? 0
            let (counter, overflow) = oldCounter.addingReportingOverflow(1)
            guard !overflow else { throw Failure.counterOverflow }
            let update = HistorySyncRecord(id: id, version: HistorySyncVersion(counter: counter, deviceID: deviceID), entry: entry)
            let merged = try HistorySyncMerge.merge(current, [update])
            try saveUnlocked(merged)
        }
    }

    private func loadUnlocked() throws -> [HistorySyncRecord] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        let header = try decoder.decode(Header.self, from: data)
        guard header.version == 1 else { throw Failure.unsupportedVersion(header.version) }
        let archive = try decoder.decode(Archive.self, from: data)
        guard archive.deviceID == deviceID else { throw Failure.deviceMismatch }
        guard Set(archive.records.map(\.id)).count == archive.records.count else { throw Failure.duplicateIdentifier }
        return try HistorySyncMerge.merge(archive.records, [])
    }

    private func saveUnlocked(_ records: [HistorySyncRecord]) throws {
        let data = try JSONEncoder().encode(Archive(version: 1, deviceID: deviceID, records: records))
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: fileURL, options: .atomic)
    }
}
