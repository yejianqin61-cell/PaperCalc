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

    public enum Failure: Error, Equatable { case unsupportedVersion(Int), conflictingIdentifier, invalidItem }
    private struct Header: Decodable { let version: Int }
    private struct Archive: Codable { let version: Int; let items: [Item] }
    private let fileURL: URL
    var recoveryCoordinationURL: URL { fileURL.appendingPathExtension("recovery") }

    public init(fileURL: URL) { self.fileURL = fileURL }

    public func load() throws -> [Item] {
        try HistorySyncFileLock.withLock(for: fileURL) { try loadUnlocked() }
    }

    /// The same ID and contents are idempotent; a conflicting ID is rejected.
    public func enqueue(_ item: Item) throws {
        guard Self.valid(item) else { throw Failure.invalidItem }
        try HistorySyncFileLock.withLock(for: fileURL) {
            var items = try loadUnlocked()
            if let existing = items.first(where: { $0.entry.id == item.entry.id }) {
                guard existing == item else { throw Failure.conflictingIdentifier }
                return
            }
            items.append(item)
            try saveUnlocked(items)
        }
    }

    public func remove(id: UUID) throws {
        try HistorySyncFileLock.withLock(for: fileURL) {
            var items = try loadUnlocked()
            guard items.contains(where: { $0.entry.id == id }) else { return }
            items.removeAll { $0.entry.id == id }
            try saveUnlocked(items)
        }
    }

    private static func valid(_ item: Item) -> Bool {
        CalculationHistoryStore.validBindings(item.entry.variableBindings)
            && (item.entry.approximateValue.map { ApproximateLiteral($0) != nil } ?? true)
            && (item.approximation.map { ApproximateLiteral($0) != nil } ?? true)
    }

    private func loadUnlocked() throws -> [Item] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        let header = try decoder.decode(Header.self, from: data)
        guard header.version == 1 else { throw Failure.unsupportedVersion(header.version) }
        let items = try decoder.decode(Archive.self, from: data).items
        guard Set(items.map(\.entry.id)).count == items.count else { throw Failure.conflictingIdentifier }
        guard items.allSatisfy(Self.valid) else { throw Failure.invalidItem }
        return items
    }

    private func saveUnlocked(_ items: [Item]) throws {
        let data = try JSONEncoder().encode(Archive(version: 1, items: items))
        try data.write(to: fileURL, options: .atomic)
    }
}
