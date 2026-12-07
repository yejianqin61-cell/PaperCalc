import Foundation
import XCTest
@testable import MathEditorCore

final class JournaledHistoryStoreTests: XCTestCase {
    private func entry(_ value: String) -> CalculationHistoryEntry {
        CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number(value)], cursor: Cursor()), formulaText: "formula \(value)", result: value, angleUnit: "DEG", displayPrecision: 10)
    }

    func testFailedWritesRemainStagedAndRecoverInOrder() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let disk = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let journalURL = root.appendingPathComponent("journal.json")
        let failing = JournaledHistoryStore(journal: PendingHistoryJournal(fileURL: journalURL), destination: FailingHistoryStore(base: disk))
        let first = entry("1"), second = entry("2")
        XCTAssertThrowsError(try failing.append(first))
        XCTAssertThrowsError(try failing.append(second))
        XCTAssertEqual(try failing.pendingWriteCount(), 2)
        XCTAssertTrue(try failing.load().isEmpty)

        let reopened = JournaledHistoryStore(journal: PendingHistoryJournal(fileURL: journalURL), destination: disk)
        try reopened.recover()
        XCTAssertEqual(try reopened.load().map(\.id), [second.id, first.id])
        XCTAssertEqual(try reopened.search("FORMULA 1").map(\.id), [first.id])
        XCTAssertEqual(try reopened.pendingWriteCount(), 0)
        try reopened.recover()
        XCTAssertEqual(try reopened.load().count, 2)
    }

    func testFailedDeletionIsHiddenAndRetriedAfterReopen() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let disk = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let journalURL = root.appendingPathComponent("journal.json")
        let first = entry("1"), second = entry("2")
        try disk.append(first)
        try disk.append(second)
        let failing = JournaledHistoryStore(journal: PendingHistoryJournal(fileURL: journalURL), destination: FailingHistoryStore(base: disk))
        XCTAssertThrowsError(try failing.delete(id: first.id))
        XCTAssertEqual(try failing.load().map(\.id), [second.id])
        XCTAssertEqual(try failing.pendingDeletionCount(), 1)
        let reopened = JournaledHistoryStore(journal: PendingHistoryJournal(fileURL: journalURL), destination: disk)
        try reopened.recover()
        XCTAssertEqual(try disk.load().map(\.id), [second.id])
        XCTAssertEqual(try reopened.pendingDeletionCount(), 0)
        XCTAssertThrowsError(try reopened.append(first))
    }
}

private final class FailingHistoryStore: CalculationHistoryAccess, @unchecked Sendable {
    enum Failure: Error { case unavailable }
    let base: CalculationHistoryStore
    init(base: CalculationHistoryStore) { self.base = base }
    func load() throws -> [CalculationHistoryEntry] { try base.load() }
    func search(_ query: String) throws -> [CalculationHistoryEntry] { try base.search(query) }
    func append(_ entry: CalculationHistoryEntry) throws { throw Failure.unavailable }
    func delete(id: UUID) throws { throw Failure.unavailable }
}
