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

    func testLocalConfigurationRejectsOverlappingPathsWithoutWriting() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let history = root.appendingPathComponent("history.json")
        let journal = root.appendingPathComponent("journal.json")
        let original = Data("preserve".utf8)
        try original.write(to: history)
        let symlink = root.appendingPathComponent("symlink.json")
        let hardlink = root.appendingPathComponent("hardlink.json")
        try FileManager.default.createSymbolicLink(at: symlink, withDestinationURL: history)
        try FileManager.default.linkItem(at: history, to: hardlink)
        for conflicting in [history, symlink, hardlink] {
            XCTAssertThrowsError(try JournaledHistoryStore.local(historyURL: history, journalURL: conflicting)) {
                XCTAssertEqual($0 as? JournaledHistoryStore.ConfigurationFailure, .overlappingPaths)
            }
        }
        for lockPath in [root.appendingPathComponent("journal.json.sync-lock"), root.appendingPathComponent("journal.json.recovery.sync-lock")] {
            XCTAssertThrowsError(try JournaledHistoryStore.local(historyURL: lockPath, journalURL: journal)) {
                XCTAssertEqual($0 as? JournaledHistoryStore.ConfigurationFailure, .overlappingPaths)
            }
        }
        XCTAssertThrowsError(try JournaledHistoryStore.local(historyURL: URL(string: "https://example.com/history")!, journalURL: journal))
        XCTAssertEqual(try Data(contentsOf: history), original)
    }

    func testLocalConfigurationSupportsSeparatePaths() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = try JournaledHistoryStore.local(historyURL: root.appendingPathComponent("history.json"), journalURL: root.appendingPathComponent("pending.json"))
        let record = entry("5")
        try store.append(record)
        XCTAssertEqual(try store.load().map(\.id), [record.id])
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
