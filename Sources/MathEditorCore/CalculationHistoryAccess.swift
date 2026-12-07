import Foundation

/// Storage operations used by the calculator's history and answer flow.
public protocol CalculationHistoryAccess: Sendable {
    func load() throws -> [CalculationHistoryEntry]
    func search(_ query: String) throws -> [CalculationHistoryEntry]
    func append(_ entry: CalculationHistoryEntry) throws
    func delete(id: UUID) throws
}
