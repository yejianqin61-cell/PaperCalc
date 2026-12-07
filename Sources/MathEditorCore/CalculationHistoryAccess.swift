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

/// Normalize operator spellings and adjacent whitespace only for search.
enum HistorySearch {
    private static func normalized(_ text: String) -> String {
        let operators: Set<Character> = ["+", "-", "*", "/", "="]
        var result = ""
        var whitespace = ""
        for original in text {
            let character: Character
            switch original {
            case "＋": character = "+"
            case "−", "－": character = "-"
            case "×", "＊": character = "*"
            case "÷", "／": character = "/"
            case "＝": character = "="
            default: character = original
            }
            if character.isWhitespace {
                whitespace.append(character)
            } else if operators.contains(character) {
                whitespace.removeAll(keepingCapacity: true)
                result.append(character)
            } else {
                if result.last.map({ !operators.contains($0) }) ?? true { result += whitespace }
                whitespace.removeAll(keepingCapacity: true)
                result.append(character)
            }
        }
        if result.last.map({ !operators.contains($0) }) ?? true { result += whitespace }
        return result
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
