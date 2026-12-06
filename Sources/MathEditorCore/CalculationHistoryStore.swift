import Foundation

/// A submitted calculation, including the editable formula and calculation settings.
public struct CalculationHistoryEntry: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let createdAt: Date
    public let snapshot: EditorSnapshot
    public let formulaText: String
    public let result: String
    public let angleUnit: String
    public let displayPrecision: Int

    public init(id: UUID = UUID(), createdAt: Date = Date(), snapshot: EditorSnapshot,
                formulaText: String, result: String, angleUnit: String, displayPrecision: Int) {
        self.id = id
        self.createdAt = createdAt
        self.snapshot = snapshot
        self.formulaText = formulaText
        self.result = result
        self.angleUnit = angleUnit
        self.displayPrecision = displayPrecision
    }
}

/// Serializes access inside this process and replaces the file atomically.
public final class CalculationHistoryStore: @unchecked Sendable {
    public enum Failure: Error, Equatable { case unsupportedVersion(Int), duplicateIdentifier }
    private struct Header: Decodable { let version: Int }
    private struct Archive: Codable { let version: Int; let entries: [CalculationHistoryEntry] }
    private static let version = 1
    private static let lock = NSLock()
    private let fileURL: URL

    public init(fileURL: URL) { self.fileURL = fileURL }

    public func load() throws -> [CalculationHistoryEntry] {
        try Self.lock.withLock { try loadUnlocked() }
    }

    public func search(_ query: String) throws -> [CalculationHistoryEntry] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let entries = try load()
        guard !term.isEmpty else { return entries }
        return entries.filter {
            $0.formulaText.localizedCaseInsensitiveContains(term) || $0.result.localizedCaseInsensitiveContains(term)
        }
    }

    /// A repeated identifier is a no-op, allowing safe retries after uncertain saves.
    public func append(_ entry: CalculationHistoryEntry) throws {
        try Self.lock.withLock {
            var entries = try loadUnlocked()
            if let existing = entries.first(where: { $0.id == entry.id }) {
                guard existing == entry else { throw Failure.duplicateIdentifier }
                return
            }
            entries.insert(entry, at: 0)
            let data = try JSONEncoder().encode(Archive(version: Self.version, entries: entries))
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: fileURL, options: .atomic)
        }
    }

    private func loadUnlocked() throws -> [CalculationHistoryEntry] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        let header = try decoder.decode(Header.self, from: data)
        guard header.version == Self.version else { throw Failure.unsupportedVersion(header.version) }
        return try decoder.decode(Archive.self, from: data).entries
    }
}
