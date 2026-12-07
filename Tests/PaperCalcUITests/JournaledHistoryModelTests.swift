import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class JournaledHistoryModelTests: XCTestCase {
    private func entry(_ value: String) -> CalculationHistoryEntry {
        CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number(value)], cursor: Cursor()), formulaText: value, result: value, angleUnit: "DEG", displayPrecision: 10)
    }

    func testStartupRecoversStagedRecordAndAnswer() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let journal = PendingHistoryJournal(fileURL: root.appendingPathComponent("pending.json"))
        let disk = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let record = entry("7")
        try journal.enqueue(.init(entry: record, answer: "7"))
        let store = JournaledHistoryStore(journal: journal, destination: disk)
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            XCTAssertFalse(model.hasDurableHistoryRecoveryFailure)
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "7")
        }
        XCTAssertEqual(try disk.load().map(\.id), [record.id])
        XCTAssertTrue(try journal.load().isEmpty)
    }

    func testStartupFailureCanRetryAndRestoreAnswer() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let journal = PendingHistoryJournal(fileURL: root.appendingPathComponent("pending.json"))
        let disk = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let destination = SwitchableHistoryStore(base: disk)
        try journal.enqueue(.init(entry: entry("8"), answer: "8"))
        let store = JournaledHistoryStore(journal: journal, destination: destination)
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run {
            XCTAssertTrue(model.hasDurableHistoryRecoveryFailure)
            XCTAssertNotNil(model.pendingHistoryNotice)
            XCTAssertFalse(model.retryPendingHistorySaves())
        }
        destination.setFailing(false)
        await MainActor.run {
            XCTAssertTrue(model.retryPendingHistorySaves())
            XCTAssertFalse(model.hasDurableHistoryRecoveryFailure)
            XCTAssertNil(model.pendingHistoryNotice)
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "8")
        }
    }

    func testFailedDeletionDoesNotRestageInMemoryWrite() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let journal = PendingHistoryJournal(fileURL: root.appendingPathComponent("pending.json"))
        let disk = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let destination = SwitchableHistoryStore(base: disk)
        let store = JournaledHistoryStore(journal: journal, destination: destination)
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run { for key in ["2", "="] { model.sendKey(key) } }
        let id = try XCTUnwrap(journal.load().first?.entry.id)
        await MainActor.run {
            XCTAssertEqual(model.pendingHistoryCount, 1)
            XCTAssertFalse(model.deleteHistory(id: id))
            XCTAssertEqual(model.pendingHistoryCount, 0)
            XCTAssertTrue(model.hasDurableHistoryRecoveryFailure)
        }
        destination.setFailing(false)
        await MainActor.run { XCTAssertTrue(model.retryPendingHistorySaves()) }
        XCTAssertTrue(try disk.load().isEmpty)
        XCTAssertEqual(try store.pendingDeletionCount(), 0)
    }
}

private final class SwitchableHistoryStore: CalculationHistoryAccess, @unchecked Sendable {
    enum Failure: Error { case unavailable }
    private let lock = NSLock()
    private var failing = true
    private let base: CalculationHistoryStore
    init(base: CalculationHistoryStore) { self.base = base }
    func setFailing(_ value: Bool) { lock.withLock { failing = value } }
    private var isFailing: Bool { lock.withLock { failing } }
    func load() throws -> [CalculationHistoryEntry] { try base.load() }
    func search(_ query: String) throws -> [CalculationHistoryEntry] { try base.search(query) }
    func append(_ entry: CalculationHistoryEntry) throws { if isFailing { throw Failure.unavailable }; try base.append(entry) }
    func delete(id: UUID) throws { if isFailing { throw Failure.unavailable }; try base.delete(id: id) }
}
