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
    /// nil denotes an older record without a binding snapshot.
    public let variableBindings: [String: String]?
    /// Full internal approximation, if retained for a non-exact result.
    public let approximateValue: String?

    public init(id: UUID = UUID(), createdAt: Date = Date(), snapshot: EditorSnapshot,
                formulaText: String, result: String, angleUnit: String, displayPrecision: Int,
                variableBindings: [String: String]? = nil, approximateValue: String? = nil) {
        self.id = id
        self.createdAt = createdAt
        self.snapshot = snapshot
        self.formulaText = formulaText
        self.result = result
        self.angleUnit = angleUnit
        self.displayPrecision = displayPrecision
        self.variableBindings = variableBindings
        self.approximateValue = approximateValue
    }
}

/// Serializes access inside this process and replaces the file atomically.
public final class CalculationHistoryStore: CalculationHistoryAccess, @unchecked Sendable {
    public enum Failure: Error, Equatable { case unsupportedVersion(Int), duplicateIdentifier, invalidBindings, invalidApproximation }
    private struct Header: Decodable { let version: Int }
    private struct Archive: Codable { let version: Int; let entries: [CalculationHistoryEntry] }
    private static let maximumVersion = 2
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
        guard Self.validBindings(entry.variableBindings) else { throw Failure.invalidBindings }
        guard entry.approximateValue.map({ ApproximateLiteral($0) != nil }) ?? true else { throw Failure.invalidApproximation }
        try Self.lock.withLock {
            var entries = try loadUnlocked()
            if let existing = entries.first(where: { $0.id == entry.id }) {
                guard existing == entry else { throw Failure.duplicateIdentifier }
                return
            }
            entries.insert(entry, at: 0)
            try saveUnlocked(entries)
        }
    }

    /// Removing an absent identifier is a no-op.
    public func delete(id: UUID) throws {
        try Self.lock.withLock {
            var entries = try loadUnlocked()
            guard entries.contains(where: { $0.id == id }) else { return }
            entries.removeAll { $0.id == id }
            try saveUnlocked(entries)
        }
    }

    private func saveUnlocked(_ entries: [CalculationHistoryEntry]) throws {
        let hasApproximateBinding = entries.contains { entry in
            entry.variableBindings?.values.contains(where: { $0.hasPrefix("≈") }) ?? false
        }
        let data = try JSONEncoder().encode(Archive(version: hasApproximateBinding ? 2 : 1, entries: entries))
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: fileURL, options: .atomic)
    }

    public static func validBindings(_ bindings: [String: String]?) -> Bool {
        guard let bindings else { return true }
        return bindings.allSatisfy { CalculationVariableStore.validName($0.key) && CalculationVariableStore.validValue($0.value) }
    }

    private func loadUnlocked() throws -> [CalculationHistoryEntry] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        let header = try decoder.decode(Header.self, from: data)
        guard (1...Self.maximumVersion).contains(header.version) else { throw Failure.unsupportedVersion(header.version) }
        let entries = try decoder.decode(Archive.self, from: data).entries
        guard Set(entries.map(\.id)).count == entries.count else { throw Failure.duplicateIdentifier }
        guard entries.allSatisfy({ entry in
            Self.validBindings(entry.variableBindings) && (header.version != 1 ||
                (entry.variableBindings?.values.allSatisfy { CalculationVariableStore.validExactValue($0) } ?? true))
        }) else { throw Failure.invalidBindings }
        guard entries.allSatisfy({ $0.approximateValue.map { ApproximateLiteral($0) != nil } ?? true }) else { throw Failure.invalidApproximation }
        return entries
    }
}
