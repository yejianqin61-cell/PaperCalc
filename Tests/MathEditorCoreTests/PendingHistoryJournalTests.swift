import Foundation
import XCTest
@testable import MathEditorCore

final class PendingHistoryJournalTests: XCTestCase {
    private func item(id: UUID = UUID(), value: String) -> PendingHistoryJournal.Item {
        let entry = CalculationHistoryEntry(id: id, snapshot: EditorSnapshot(expression: [.number(value)], cursor: Cursor()), formulaText: value, result: value, angleUnit: "DEG", displayPrecision: 10)
        return PendingHistoryJournal.Item(entry: entry, answer: value)
    }

    func testReopenPreservesOrderAndIdempotence() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("pending.json")
        let first = item(value: "1"), second = item(value: "2")
        let writer = PendingHistoryJournal(fileURL: url)
        try writer.enqueue(first)
        try writer.enqueue(second)
        try writer.enqueue(first)
        let reopened = PendingHistoryJournal(fileURL: url)
        XCTAssertEqual(try reopened.load(), [first, second])
        XCTAssertThrowsError(try reopened.enqueue(item(id: first.entry.id, value: "3")))
        XCTAssertEqual(try reopened.load(), [first, second])
        try reopened.remove(id: first.entry.id)
        try reopened.remove(id: first.entry.id)
        XCTAssertEqual(try writer.load(), [second])
    }

    func testUnsupportedOrCorruptArchiveIsNotOverwritten() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("pending.json")
        let journal = PendingHistoryJournal(fileURL: url)
        for bytes in [Data("{\"version\":99}".utf8), Data("{\"version\":2,\"items\":[]}".utf8), Data("{\"version\":3,\"items\":[],\"deletions\":[]}".utf8), Data("not json".utf8)] {
            try bytes.write(to: url)
            XCTAssertThrowsError(try journal.enqueue(item(value: "1")))
            XCTAssertThrowsError(try journal.remove(id: UUID()))
            XCTAssertEqual(try Data(contentsOf: url), bytes)
        }
    }

    func testConcurrentInstancesPreserveAllItems() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("pending.json")
        let items = (0..<20).map { item(value: String($0)) }
        let errors = ErrorCollector()
        DispatchQueue.concurrentPerform(iterations: items.count) { index in
            do { try PendingHistoryJournal(fileURL: url).enqueue(items[index]) }
            catch { errors.append(String(describing: error)) }
        }
        XCTAssertTrue(errors.values.isEmpty, "\(errors.values)")
        XCTAssertEqual(Set(try PendingHistoryJournal(fileURL: url).load().map(\.entry.id)), Set(items.map(\.entry.id)))
    }
}

private final class ErrorCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [String] = []
    func append(_ value: String) { lock.withLock { storage.append(value) } }
    var values: [String] { lock.withLock { storage } }
}
