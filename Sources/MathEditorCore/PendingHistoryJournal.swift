import Foundation

/// Durable staging for history writes. Callers must reconcile entries with the
/// destination before removing them; this journal does not perform retries.
public final class PendingHistoryJournal: @unchecked Sendable {
    public struct Item: Codable, Equatable, Sendable {
        public let entry: CalculationHistoryEntry
        public let answer: String
        public let approximation: String?

        public init(entry: CalculationHistoryEntry, answer: String, approximation: String? = nil) {
            self.entry = entry
            self.answer = answer
            self.approximation = approximation
        }
    }

    public enum Failure: Error, Equatable { case unsupportedVersion(Int), conflictingIdentifier, invalidItem, deletionPending }
    private struct Header: Decodable { let version: Int }
    private struct Archive: Codable { let version: Int; var items: [Item]; var deletions: [UUID]?; var deletedIDs: [UUID]? }
    private let fileURL: URL
    var recoveryCoordinationURL: URL { fileURL.appendingPathExtension("recovery") }

    public init(fileURL: URL) { self.fileURL = fileURL }

    public func load() throws -> [Item] {
        try HistorySyncFileLock.withLock(for: fileURL) { try loadUnlocked().items }
    }

    /// The same ID and contents are idempotent; a conflicting ID is rejected.
    public func enqueue(_ item: Item) throws {
        guard Self.valid(item) else { throw Failure.invalidItem }
        try HistorySyncFileLock.withLock(for: fileURL) {
            var archive = try loadUnlocked()
            guard !(archive.deletions ?? []).contains(item.entry.id),
                  !(archive.deletedIDs ?? []).contains(item.entry.id) else { throw Failure.deletionPending }
            if let existing = archive.items.first(where: { $0.entry.id == item.entry.id }) {
                guard existing == item else { throw Failure.conflictingIdentifier }
                return
            }
            archive.items.append(item)
            try saveUnlocked(archive)
        }
    }

    public func remove(id: UUID) throws {
        try HistorySyncFileLock.withLock(for: fileURL) {
            var archive = try loadUnlocked()
            guard archive.items.contains(where: { $0.entry.id == id }) else { return }
            archive.items.removeAll { $0.entry.id == id }
            try saveUnlocked(archive)
        }
    }

    func pendingDeletions() throws -> [UUID] {
        try HistorySyncFileLock.withLock(for: fileURL) { try loadUnlocked().deletions ?? [] }
    }

    func hasDeletion(id: UUID) throws -> Bool {
        try HistorySyncFileLock.withLock(for: fileURL) {
            let archive = try loadUnlocked()
            return (archive.deletions ?? []).contains(id) || (archive.deletedIDs ?? []).contains(id)
        }
    }

    func stageDeletion(id: UUID) throws {
        try HistorySyncFileLock.withLock(for: fileURL) {
            var archive = try loadUnlocked()
            if (archive.deletedIDs ?? []).contains(id) { return }
            archive.items.removeAll { $0.entry.id == id }
            var deletions = archive.deletions ?? []
            if !deletions.contains(id) { deletions.append(id) }
            archive.deletions = deletions
            try saveUnlocked(archive)
        }
    }

    func confirmDeletion(id: UUID) throws {
        try HistorySyncFileLock.withLock(for: fileURL) {
            var archive = try loadUnlocked()
            guard (archive.deletions ?? []).contains(id) else { return }
            archive.deletions?.removeAll { $0 == id }
            var deletedIDs = archive.deletedIDs ?? []
            if !deletedIDs.contains(id) { deletedIDs.append(id) }
            archive.deletedIDs = deletedIDs
            try saveUnlocked(archive)
        }
    }

    private static func valid(_ item: Item) -> Bool {
        CalculationHistoryStore.validBindings(item.entry.variableBindings)
            && (item.entry.approximateValue.map { ApproximateLiteral($0) != nil } ?? true)
            && (item.approximation.map { ApproximateLiteral($0) != nil } ?? true)
    }

    private func loadUnlocked() throws -> Archive {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return Archive(version: 3, items: [], deletions: [], deletedIDs: []) }
        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        let header = try decoder.decode(Header.self, from: data)
        guard (1...3).contains(header.version) else { throw Failure.unsupportedVersion(header.version) }
        let archive = try decoder.decode(Archive.self, from: data)
        let deletions = archive.deletions ?? []
        let deletedIDs = archive.deletedIDs ?? []
        let itemIDs = Set(archive.items.map(\.entry.id))
        guard (header.version == 1 || archive.deletions != nil),
              (header.version != 1 || deletions.isEmpty),
              (header.version != 3 || archive.deletedIDs != nil),
              (header.version == 3 || deletedIDs.isEmpty),
              itemIDs.count == archive.items.count,
              Set(deletions).count == deletions.count,
              Set(deletedIDs).count == deletedIDs.count,
              itemIDs.isDisjoint(with: Set(deletions)),
              itemIDs.isDisjoint(with: Set(deletedIDs)),
              Set(deletions).isDisjoint(with: Set(deletedIDs)) else { throw Failure.conflictingIdentifier }
        guard archive.items.allSatisfy(Self.valid) else { throw Failure.invalidItem }
        return archive
    }

    private func saveUnlocked(_ archive: Archive) throws {
        let data = try JSONEncoder().encode(Archive(version: 3, items: archive.items, deletions: archive.deletions ?? [], deletedIDs: archive.deletedIDs ?? []))
        try data.write(to: fileURL, options: .atomic)
    }
}
