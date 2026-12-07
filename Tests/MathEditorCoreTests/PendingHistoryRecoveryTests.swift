import Foundation
import XCTest
@testable import MathEditorCore

final class PendingHistoryRecoveryTests: XCTestCase {
    private func item(_ value: String) -> PendingHistoryJournal.Item {
        let entry = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number(value)], cursor: Cursor()), formulaText: value, result: value, angleUnit: "DEG", displayPrecision: 10)
        return PendingHistoryJournal.Item(entry: entry, answer: value)
    }

    func testReopenAfterUncertainWriteReplaysInOrderWithoutDuplicates() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let journalURL = root.appendingPathComponent("pending.json")
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let first = item("1"), second = item("2")
        let initial = PendingHistoryRecovery(journal: PendingHistoryJournal(fileURL: journalURL), destination: LostResponseStore(base: store))
        try initial.stage(first)
        try initial.stage(second)
        XCTAssertThrowsError(try initial.replayNext())
        XCTAssertEqual(try store.load().map(\.result), ["1"])
        XCTAssertEqual(try PendingHistoryJournal(fileURL: journalURL).load(), [first, second])

        let reopened = PendingHistoryRecovery(journal: PendingHistoryJournal(fileURL: journalURL), destination: store)
        XCTAssertEqual(try reopened.replayNext(), first)
        XCTAssertEqual(try reopened.replayNext(), second)
        XCTAssertNil(try reopened.replayNext())
        XCTAssertEqual(try store.load().map(\.result), ["2", "1"])
        XCTAssertTrue(try PendingHistoryJournal(fileURL: journalURL).load().isEmpty)
    }

    func testCorruptJournalDoesNotWriteDestination() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("pending.json")
        let original = Data("{\"version\":99}".utf8)
        try original.write(to: url)
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let recovery = PendingHistoryRecovery(journal: PendingHistoryJournal(fileURL: url), destination: store)
        XCTAssertThrowsError(try recovery.stage(item("1")))
        XCTAssertThrowsError(try recovery.replayNext())
        XCTAssertEqual(try Data(contentsOf: url), original)
        XCTAssertTrue(try store.load().isEmpty)
    }

    func testInterruptedDeletionCannotResurrectStagedWrite() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("pending.json")
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let pending = item("1")
        let recovery = PendingHistoryRecovery(journal: PendingHistoryJournal(fileURL: url), destination: LostDeleteResponseStore(base: store))
        try recovery.stage(pending)
        try store.append(pending.entry)
        XCTAssertThrowsError(try recovery.delete(id: pending.entry.id))
        XCTAssertTrue(try store.load().isEmpty)
        XCTAssertThrowsError(try recovery.stage(pending))
        let journal = PendingHistoryJournal(fileURL: url)
        XCTAssertTrue(try journal.load().isEmpty)
        XCTAssertEqual(try journal.pendingDeletions(), [pending.entry.id])

        let reopened = PendingHistoryRecovery(journal: journal, destination: store)
        XCTAssertNil(try reopened.replayNext())
        XCTAssertTrue(try store.load().isEmpty)
        XCTAssertTrue(try journal.pendingDeletions().isEmpty)
        XCTAssertThrowsError(try reopened.stage(pending))
    }

    func testVersionOneJournalMigratesWhenStagingDeletion() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("pending.json")
        try Data("{\"version\":1,\"items\":[]}".utf8).write(to: url)
        let journal = PendingHistoryJournal(fileURL: url)
        let id = UUID()
        XCTAssertTrue(try journal.load().isEmpty)
        try journal.stageDeletion(id: id)
        XCTAssertEqual(try journal.pendingDeletions(), [id])
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        XCTAssertEqual(object["version"] as? Int, 3)
    }

    func testReopenAppliesDeletionRecordedBeforeDestinationChange() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let journal = PendingHistoryJournal(fileURL: root.appendingPathComponent("pending.json"))
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let pending = item("3")
        try store.append(pending.entry)
        try journal.enqueue(pending)
        try journal.stageDeletion(id: pending.entry.id)
        let reopened = PendingHistoryRecovery(journal: journal, destination: store)
        XCTAssertNil(try reopened.replayNext())
        XCTAssertTrue(try store.load().isEmpty)
        XCTAssertTrue(try journal.pendingDeletions().isEmpty)
    }

    func testVersionTwoDeletionMigratesAndRejectsStaleWrite() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("pending.json")
        let pending = item("5")
        let oldArchive: [String: Any] = ["version": 2, "items": [], "deletions": [pending.entry.id.uuidString]]
        try JSONSerialization.data(withJSONObject: oldArchive).write(to: url)
        let journal = PendingHistoryJournal(fileURL: url)
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        try store.append(pending.entry)
        let recovery = PendingHistoryRecovery(journal: journal, destination: store)
        XCTAssertNil(try recovery.replayNext())
        XCTAssertTrue(try store.load().isEmpty)
        XCTAssertThrowsError(try recovery.stage(pending))
        let reopened = PendingHistoryRecovery(journal: PendingHistoryJournal(fileURL: url), destination: store)
        XCTAssertThrowsError(try reopened.stage(pending))
    }
}

private final class LostResponseStore: CalculationHistoryAccess, @unchecked Sendable {
    enum Failure: Error { case responseLost }
    private let base: CalculationHistoryStore
    init(base: CalculationHistoryStore) { self.base = base }
    func load() throws -> [CalculationHistoryEntry] { try base.load() }
    func search(_ query: String) throws -> [CalculationHistoryEntry] { try base.search(query) }
    func delete(id: UUID) throws { try base.delete(id: id) }
    func append(_ entry: CalculationHistoryEntry) throws { try base.append(entry); throw Failure.responseLost }
}

private final class LostDeleteResponseStore: CalculationHistoryAccess, @unchecked Sendable {
    enum Failure: Error { case responseLost }
    private let base: CalculationHistoryStore
    init(base: CalculationHistoryStore) { self.base = base }
    func load() throws -> [CalculationHistoryEntry] { try base.load() }
    func search(_ query: String) throws -> [CalculationHistoryEntry] { try base.search(query) }
    func append(_ entry: CalculationHistoryEntry) throws { try base.append(entry) }
    func delete(id: UUID) throws { try base.delete(id: id); throw Failure.responseLost }
}
