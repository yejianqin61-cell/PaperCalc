import Foundation

/// Storage operations used by the calculator's history and answer flow.
public protocol CalculationHistoryAccess: Sendable {
    func load() throws -> [CalculationHistoryEntry]
    func search(_ query: String) throws -> [CalculationHistoryEntry]
    func append(_ entry: CalculationHistoryEntry) throws
    func delete(id: UUID) throws
}

public protocol RecoverableHistoryAccess: CalculationHistoryAccess {
    func recover() throws
    func hasRecordedDeletion(id: UUID) throws -> Bool
}

/// Explicit failure when history cannot be configured; never falls back to a
/// different destination or claims that a write succeeded.
public struct UnavailableHistoryStore: CalculationHistoryAccess {
    public enum Failure: Error { case unavailable }
    public init() {}
    public func load() throws -> [CalculationHistoryEntry] { throw Failure.unavailable }
    public func search(_ query: String) throws -> [CalculationHistoryEntry] { throw Failure.unavailable }
    public func append(_ entry: CalculationHistoryEntry) throws { throw Failure.unavailable }
    public func delete(id: UUID) throws { throw Failure.unavailable }
}

/// Normalize alternate keyboard and display spellings only for search.
enum HistorySearch {
    private static func normalized(_ text: String) -> String {
        String(text.map { character in
            switch character {
            case "−": return "-"
            case "×": return "*"
            case "÷": return "/"
            default: return character
            }
        })
    }

    static func filter(_ entries: [CalculationHistoryEntry], query: String) -> [CalculationHistoryEntry] {
        let term = normalized(query.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !term.isEmpty else { return entries }
        return entries.filter {
            normalized($0.formulaText).localizedCaseInsensitiveContains(term) ||
                normalized($0.result).localizedCaseInsensitiveContains(term)
        }
    }
}
