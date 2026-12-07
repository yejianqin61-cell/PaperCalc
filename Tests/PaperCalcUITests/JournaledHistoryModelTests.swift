import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class JournaledHistoryModelTests: XCTestCase {
    func testSearchFailureRemainsRetryableUntilSearchSucceeds() async {
        let store = SearchFailingHistoryStore()
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run {
            XCTAssertNil(model.historyError)
            XCTAssertTrue(model.historySearch("7").isEmpty)
            XCTAssertTrue(model.hasHistorySearchFailure)
            XCTAssertTrue(model.needsHistoryReadRetry)
            XCTAssertTrue(model.refreshExternalHistory())
            XCTAssertEqual(model.historyError, "历史读取失败")
        }
        store.setFailing(false)
        await MainActor.run {
            XCTAssertEqual(model.historySearch("7").map(\.result), ["7"])
            XCTAssertFalse(model.hasHistorySearchFailure)
            XCTAssertFalse(model.needsHistoryReadRetry)
            XCTAssertNil(model.historyError)
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "7")
        }
    }

    func testStartupReadFailureCanBeRetriedWithoutLosingAnswer() async {
        let store = RecoverableReadFailureStore()
        store.setFailure(recover: false, load: true)
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run {
            XCTAssertTrue(model.hasUnrefreshedHistoryAnswer)
            XCTAssertEqual(model.historyError, "历史读取失败")
            XCTAssertFalse(model.refreshExternalHistory())
            XCTAssertTrue(model.hasUnrefreshedHistoryAnswer)
        }
        store.setFailure(recover: false, load: false)
        await MainActor.run {
            XCTAssertEqual(model.historySearch("").map(\.result), ["7"])
            XCTAssertTrue(model.hasUnrefreshedHistoryAnswer)
            XCTAssertEqual(model.historyError, "历史读取失败")
            XCTAssertTrue(model.refreshExternalHistory())
            XCTAssertFalse(model.hasUnrefreshedHistoryAnswer)
            XCTAssertNil(model.historyError)
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "7")
        }
    }

    func testRetryReportsReadFailureAndCanRecover() async {
        let store = RecoverableReadFailureStore()
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run {
            XCTAssertTrue(model.hasDurableHistoryRecoveryFailure)
            store.setFailure(recover: false, load: true)
            let before = store.loadCount
            XCTAssertFalse(model.retryPendingHistorySaves())
            XCTAssertEqual(store.loadCount, before + 1)
            XCTAssertTrue(model.hasDurableHistoryRecoveryFailure)
            XCTAssertEqual(model.historyError, "历史恢复失败；历史读取失败")
            store.setFailure(recover: false, load: false)
            XCTAssertTrue(model.retryPendingHistorySaves())
            XCTAssertFalse(model.hasDurableHistoryRecoveryFailure)
            XCTAssertNil(model.historyError)
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "7")
        }
    }
    private func entry(_ value: String) -> CalculationHistoryEntry {
        CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number(value)], cursor: Cursor()), formulaText: value, result: value, angleUnit: "DEG", displayPrecision: 10)
    }

    func testLocalJournaledStoreKeepsLegacyHistoryAndAnswerAcrossRestart() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let historyURL = root.appendingPathComponent("history.json")
        let journalURL = root.appendingPathComponent("pending-history.json")
        try CalculationHistoryStore(fileURL: historyURL).append(entry("5"))
        let store = try JournaledHistoryStore.local(historyURL: historyURL, journalURL: journalURL)
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "5")
            for key in ["AC", "9", "="] { model.sendKey(key) }
            XCTAssertNil(model.historyError)
        }
        let reopened = try JournaledHistoryStore.local(historyURL: historyURL, journalURL: journalURL)
        XCTAssertEqual(try reopened.load().map(\.result), ["9", "5"])
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: reopened)
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "9")
        }
    }

    func testSearchAlternateMinusAfterRestartAndRestore() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let historyURL = root.appendingPathComponent("history.json")
        let journalURL = root.appendingPathComponent("pending-history.json")
        let store = try JournaledHistoryStore.local(historyURL: historyURL, journalURL: journalURL)
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            for key in ["9", "−", "2", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "7")
            XCTAssertNil(model.historyError)
        }
        let reopened = try JournaledHistoryStore.local(historyURL: historyURL, journalURL: journalURL)
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: reopened)
            let matches = model.historySearch("9 − 2")
            XCTAssertEqual(matches.count, 1)
            guard let entry = matches.first else { return }
            XCTAssertEqual(entry.formulaText, "9-2")
            model.restoreHistory(entry)
            XCTAssertEqual(model.calculationPreview, "7")
            XCTAssertNil(model.historyError)
        }
    }

    func testUnavailableHistoryReportsFailureWithoutHidingCalculation() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: UnavailableHistoryStore())
            XCTAssertEqual(model.historyError, "历史读取失败")
            for key in ["1", "+", "1", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "2")
            XCTAssertEqual(model.historyError, "历史保存失败；历史读取失败")
            XCTAssertEqual(model.pendingHistoryCount, 1)
            XCTAssertFalse(model.retryPendingHistorySaves())
        }
    }

    func testExternalRefreshPreservesPendingHistoryUntilRetry() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let disk = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let destination = SwitchableHistoryStore(base: disk)
        let journal = PendingHistoryJournal(fileURL: root.appendingPathComponent("pending.json"))
        let store = JournaledHistoryStore(journal: journal, destination: destination)
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        try disk.append(entry("7"))
        await MainActor.run {
            for key in ["3", "="] { model.sendKey(key) }
            XCTAssertEqual(model.pendingHistoryCount, 1)
            XCTAssertTrue(model.refreshExternalHistory())
            XCTAssertEqual(model.pendingHistoryCount, 1)
            XCTAssertNotNil(model.pendingHistoryNotice)
            XCTAssertNotNil(model.historyError)
            model.sendKey("AC")
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "7")
        }
        destination.setFailing(false)
        await MainActor.run {
            XCTAssertTrue(model.retryPendingHistorySaves())
            XCTAssertEqual(model.pendingHistoryCount, 0)
            XCTAssertNil(model.pendingHistoryNotice)
            model.sendKey("AC")
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "3")
        }
        XCTAssertEqual(try store.load().map(\.result), ["3", "7"])
    }

    func testRetryableConfigurationRestoresExistingAnswer() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let history = root.appendingPathComponent("history.json")
        let journal = root.appendingPathComponent("pending.json")
        try CalculationHistoryStore(fileURL: history).append(entry("5"))
        try FileManager.default.linkItem(at: history, to: journal)
        let store = RetryableLocalHistoryStore(historyURL: history, journalURL: journal)
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run {
            XCTAssertTrue(model.hasDurableHistoryRecoveryFailure)
            XCTAssertFalse(model.retryPendingHistorySaves())
        }
        try FileManager.default.removeItem(at: journal)
        await MainActor.run {
            XCTAssertTrue(model.retryPendingHistorySaves())
            XCTAssertFalse(model.hasDurableHistoryRecoveryFailure)
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "5")
        }
        XCTAssertEqual(try store.load().map(\.result), ["5"])
    }

    func testRetryableConfigurationPersistsSessionPendingEntry() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let history = root.appendingPathComponent("history.json")
        let journal = root.appendingPathComponent("pending.json")
        try CalculationHistoryStore(fileURL: history).append(entry("5"))
        try FileManager.default.linkItem(at: history, to: journal)
        let store = RetryableLocalHistoryStore(historyURL: history, journalURL: journal)
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run {
            for key in ["3", "="] { model.sendKey(key) }
            XCTAssertEqual(model.pendingHistoryCount, 1)
            XCTAssertTrue(model.hasDurableHistoryRecoveryFailure)
        }
        try FileManager.default.removeItem(at: journal)
        await MainActor.run {
            XCTAssertTrue(model.retryPendingHistorySaves())
            XCTAssertEqual(model.pendingHistoryCount, 0)
            XCTAssertNil(model.historyError)
            model.sendKey("AC")
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "3")
        }
        XCTAssertEqual(try store.load().map(\.result), ["3", "5"])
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
            XCTAssertEqual(model.historyRevision, 0)
            XCTAssertNotNil(model.pendingHistoryNotice)
            XCTAssertFalse(model.retryPendingHistorySaves())
            XCTAssertEqual(model.historyRevision, 1)
        }
        destination.setFailing(false)
        await MainActor.run {
            XCTAssertTrue(model.retryPendingHistorySaves())
            XCTAssertFalse(model.hasDurableHistoryRecoveryFailure)
            XCTAssertEqual(model.historyRevision, 2)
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
            let beforeDeletion = model.historyRevision
            XCTAssertFalse(model.deleteHistory(id: id))
            XCTAssertEqual(model.historyRevision, beforeDeletion + 1)
            XCTAssertEqual(model.pendingHistoryCount, 0)
            XCTAssertTrue(model.hasDurableHistoryRecoveryFailure)
        }
        destination.setFailing(false)
        await MainActor.run { XCTAssertTrue(model.retryPendingHistorySaves()) }
        XCTAssertTrue(try disk.load().isEmpty)
        XCTAssertEqual(try store.pendingDeletionCount(), 0)
    }

    func testPartialRecoveryInvalidatesHistoryBeforeLaterRetry() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let journal = PendingHistoryJournal(fileURL: root.appendingPathComponent("pending.json"))
        let disk = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let destination = BudgetHistoryStore(base: disk)
        for value in ["7", "8", "9"] { try journal.enqueue(.init(entry: entry(value), answer: value)) }
        let store = JournaledHistoryStore(journal: journal, destination: destination)
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        destination.setBudget(1)
        await MainActor.run {
            XCTAssertFalse(model.retryPendingHistorySaves())
            XCTAssertEqual(model.historyRevision, 1)
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "7")
        }
        XCTAssertEqual(try store.load().map(\.result), ["7"])
        XCTAssertEqual(try store.pendingWriteCount(), 2)
        destination.setBudget(10)
        await MainActor.run {
            XCTAssertTrue(model.retryPendingHistorySaves())
            XCTAssertEqual(model.historyRevision, 2)
            model.sendKey("AC")
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "9")
        }
        XCTAssertEqual(try store.load().map(\.result), ["9", "8", "7"])
    }
}

private final class SearchFailingHistoryStore: CalculationHistoryAccess, @unchecked Sendable {
    enum Failure: Error { case unavailable }
    private let lock = NSLock()
    private var failing = true
    private let entry = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number("7")], cursor: Cursor()), formulaText: "7", result: "7", angleUnit: "DEG", displayPrecision: 10)
    func setFailing(_ value: Bool) { lock.withLock { failing = value } }
    func load() throws -> [CalculationHistoryEntry] { [entry] }
    func search(_ query: String) throws -> [CalculationHistoryEntry] {
        if lock.withLock({ failing }) { throw Failure.unavailable }
        return query.isEmpty || entry.formulaText.contains(query) ? [entry] : []
    }
    func append(_ entry: CalculationHistoryEntry) throws { throw Failure.unavailable }
    func delete(id: UUID) throws { throw Failure.unavailable }
}

private final class RecoverableReadFailureStore: RecoverableHistoryAccess, @unchecked Sendable {
    enum Failure: Error { case unavailable }
    private let lock = NSLock()
    private var failRecovery = true
    private var failRead = false
    private var reads = 0
    var loadCount: Int { lock.withLock { reads } }
    private let entry = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number("7")], cursor: Cursor()), formulaText: "7", result: "7", angleUnit: "DEG", displayPrecision: 10)
    func setFailure(recover: Bool, load: Bool) { lock.withLock { failRecovery = recover; failRead = load } }
    func recover() throws { if lock.withLock({ failRecovery }) { throw Failure.unavailable } }
    func load() throws -> [CalculationHistoryEntry] {
        let fails = lock.withLock { reads += 1; return failRead }
        if fails { throw Failure.unavailable }
        return [entry]
    }
    func search(_ query: String) throws -> [CalculationHistoryEntry] { try load() }
    func append(_ entry: CalculationHistoryEntry) throws { throw Failure.unavailable }
    func delete(id: UUID) throws { throw Failure.unavailable }
    func hasRecordedDeletion(id: UUID) throws -> Bool { false }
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

private final class BudgetHistoryStore: CalculationHistoryAccess, @unchecked Sendable {
    enum Failure: Error { case unavailable }
    private let lock = NSLock()
    private var budget = 0
    private let base: CalculationHistoryStore
    init(base: CalculationHistoryStore) { self.base = base }
    func setBudget(_ value: Int) { lock.withLock { budget = value } }
    func load() throws -> [CalculationHistoryEntry] { try base.load() }
    func search(_ query: String) throws -> [CalculationHistoryEntry] { try base.search(query) }
    func delete(id: UUID) throws { try base.delete(id: id) }
    func append(_ entry: CalculationHistoryEntry) throws {
        let permitted = lock.withLock { if budget == 0 { return false }; budget -= 1; return true }
        guard permitted else { throw Failure.unavailable }
        try base.append(entry)
    }
}
