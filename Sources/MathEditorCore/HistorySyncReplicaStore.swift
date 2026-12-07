import Foundation

/// Local sync metadata only; the caller supplies and retains a stable device ID.
/// Access uses an advisory lock shared by cooperating processes.
public final class HistorySyncReplicaStore: CalculationHistoryAccess, @unchecked Sendable {
    public enum Failure: Error, Equatable { case unsupportedVersion(Int), deviceMismatch, duplicateIdentifier, counterOverflow, legacyConflict(UUID) }
    public struct ImportResult: Equatable, Sendable {
        public let imported: Int
        public let alreadyPresent: Int
        public let tombstonesPreserved: Int
    }
    private struct Header: Decodable { let version: Int }
    private struct Archive: Codable {
        let version: Int
        let deviceID: UUID
        let records: [HistorySyncRecord]
    }
    private let fileURL: URL
    private let deviceID: UUID

    public init(fileURL: URL, deviceID: UUID) {
        self.fileURL = fileURL
        self.deviceID = deviceID
    }

    public func snapshot() throws -> [HistorySyncRecord] {
        try loadUnlocked()
    }

    /// Materialize an empty archive so activation can detect later data loss.
    func ensureInitialized() throws {
        try withFileLock {
            let current = try loadUnlocked()
            if !FileManager.default.fileExists(atPath: fileURL.path) { try saveUnlocked(current) }
        }
    }

    /// Visible entries sort by creation time descending; UUID breaks ties so
    /// replicas converge on the same presentation order.
    public func visibleEntries() throws -> [CalculationHistoryEntry] {
        try snapshot().compactMap(\.entry).sorted { left, right in
            left.createdAt == right.createdAt ? left.id.uuidString < right.id.uuidString : left.createdAt > right.createdAt
        }
    }

    public func load() throws -> [CalculationHistoryEntry] { try visibleEntries() }

    /// Preserves the calculator history contract: an existing ID is immutable.
    public func append(_ entry: CalculationHistoryEntry) throws {
        try withFileLock {
            let current = try loadUnlocked()
            if let previous = current.first(where: { $0.id == entry.id }) {
                guard previous.entry == entry else { throw Failure.duplicateIdentifier }
                return
            }
            let record = HistorySyncRecord(id: entry.id, version: HistorySyncVersion(counter: 1, deviceID: deviceID), entry: entry)
            let merged = try HistorySyncMerge.merge(current, [record])
            try saveUnlocked(merged)
        }
    }

    public func search(_ query: String) throws -> [CalculationHistoryEntry] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let entries = try visibleEntries()
        guard !term.isEmpty else { return entries }
        return entries.filter {
            $0.formulaText.localizedCaseInsensitiveContains(term) || $0.result.localizedCaseInsensitiveContains(term)
        }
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
        try withFileLock {
            let current = try loadUnlocked()
            let merged = try HistorySyncMerge.merge(current, remote)
            guard merged != current else { return }
            try saveUnlocked(merged)
        }
    }

    /// Imports one snapshot without changing the legacy store. Repeating this
    /// method imports entries added since the prior snapshot; tombstones win.
    public func importLegacy(from legacy: CalculationHistoryStore) throws -> ImportResult {
        let entries = try legacy.load()
        return try withFileLock {
            let current = try loadUnlocked()
            let existing = Dictionary(uniqueKeysWithValues: current.map { ($0.id, $0) })
            var added: [HistorySyncRecord] = []
            var present = 0, deleted = 0
            for entry in entries {
                try Task<Never, Never>.checkCancellation()
                if let prior = existing[entry.id] {
                    guard let priorEntry = prior.entry else { deleted += 1; continue }
                    guard priorEntry == entry else { throw Failure.legacyConflict(entry.id) }
                    present += 1
                } else {
                    added.append(HistorySyncRecord(id: entry.id, version: HistorySyncVersion(counter: 1, deviceID: deviceID), entry: entry))
                }
            }
            if !added.isEmpty {
                let merged = try HistorySyncMerge.merge(current, added)
                try saveUnlocked(merged)
            }
            return ImportResult(imported: added.count, alreadyPresent: present, tombstonesPreserved: deleted)
        }
    }

    private func change(id: UUID, entry: CalculationHistoryEntry?) throws {
        try withFileLock {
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

    private func withFileLock<T>(_ body: () throws -> T) throws -> T {
        try HistorySyncFileLock.withLock(for: fileURL, body)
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
