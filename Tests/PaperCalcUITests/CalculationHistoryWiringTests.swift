import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class CalculationHistoryWiringTests: XCTestCase {
    func testHistoryRevisionChangesOnlyForCommittedHistoryOperations() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run {
            let initial = model.historyRevision
            for key in ["2", "+", "3"] { model.sendKey(key) }
            XCTAssertEqual(model.historyRevision, initial)
            model.sendKey("=")
            XCTAssertEqual(model.historyRevision, initial + 1)
            _ = model.historySearch("")
            XCTAssertEqual(model.historyRevision, initial + 1)
        }
        let id = try XCTUnwrap(store.load().first?.id)
        await MainActor.run {
            let before = model.historyRevision
            XCTAssertTrue(model.deleteHistory(id: id))
            XCTAssertEqual(model.historyRevision, before + 1)
            let unavailable = CalculatorScreenModel(enableAnimation: false, historyStore: UnavailableHistoryStore())
            for key in ["2", "="] { unavailable.sendKey(key) }
            XCTAssertEqual(unavailable.historyRevision, 0)
        }
    }
    func testDeleteHistoryFromBothStorageBackends() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let legacy = CalculationHistoryStore(fileURL: root.appendingPathComponent("legacy.json"))
        let replica = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("replica.json"), deviceID: UUID())
        for store: any CalculationHistoryAccess in [legacy, replica] {
            let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
            await MainActor.run {
                for key in ["2", "+", "3", "=", "AC", "7", "="] { model.sendKey(key) }
            }
            let matched = await MainActor.run { model.historySearch("2+3") }
            XCTAssertEqual(matched.count, 1)
            let success = await MainActor.run { model.deleteHistory(id: matched[0].id) }
            XCTAssertTrue(success)
            XCTAssertEqual(try store.load().map(\.result), ["7"])
            let search = await MainActor.run { model.historySearch("2+3") }
            XCTAssertTrue(search.isEmpty)
        }
        XCTAssertEqual(try replica.snapshot().filter { $0.entry == nil }.count, 1)
        let peer = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("peer.json"), deviceID: UUID())
        try peer.merge(replica.snapshot())
        XCTAssertEqual(try peer.load().map(\.result), ["7"])
        XCTAssertEqual(try peer.snapshot().filter { $0.entry == nil }.count, 1)
    }

    func testDeleteFailureIsReportedWithoutChangingStoredBytes() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("history.json")
        let original = Data("{\"version\":99}".utf8)
        try original.write(to: url)
        let store = CalculationHistoryStore(fileURL: url)
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            XCTAssertFalse(model.deleteHistory(id: UUID()))
            XCTAssertEqual(model.historyError, "历史读取失败；历史删除失败")
        }
        XCTAssertEqual(try Data(contentsOf: url), original)
    }
    func testInjectedSyncReplicaSupportsCalculatorHistoryFlow() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let device = UUID()
        let url = root.appendingPathComponent("replica.json")
        let replica = HistorySyncReplicaStore(fileURL: url, deviceID: device)
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: replica) }
        await MainActor.run { for key in ["2", "+", "3"] { model.sendKey(key) } }
        XCTAssertTrue(try replica.load().isEmpty)
        await MainActor.run { model.sendKey("=") }
        let entries = try replica.load()
        XCTAssertEqual(entries.map(\.result), ["5"])
        await MainActor.run {
            model.sendKey("AC")
            model.restoreHistory(entries[0])
            XCTAssertEqual(model.calculationPreview, "5")
            XCTAssertEqual(model.historySearch("2+3").count, 1)
        }
        let reopened = HistorySyncReplicaStore(fileURL: url, deviceID: device)
        await MainActor.run {
            let restarted = CalculatorScreenModel(enableAnimation: false, historyStore: reopened)
            restarted.sendKey("ANS")
            XCTAssertNil(restarted.answerError)
            XCTAssertEqual(restarted.calculationPreview, "5")
        }
    }

    func testInjectedSyncReplicaSaveFailurePreservesResult() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let blocker = root.appendingPathComponent("blocker")
        try Data("preserve".utf8).write(to: blocker)
        let replica = HistorySyncReplicaStore(fileURL: blocker.appendingPathComponent("replica"), deviceID: UUID())
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: replica)
            for key in ["1", "+", "1", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "2")
            XCTAssertNotNil(model.historyError)
        }
        XCTAssertEqual(try Data(contentsOf: blocker), Data("preserve".utf8))
    }
    func testOnlySuccessfulEqualsIsSavedAndCanBeRestored() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run { for key in ["2", "+", "3"] { model.sendKey(key) } }
        XCTAssertTrue(try store.load().isEmpty)
        await MainActor.run { model.sendKey("=") }
        let entries = try store.load()
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.result, "5")
        await MainActor.run {
            model.sendKey("AC")
            model.restoreHistory(entries[0])
            XCTAssertEqual(model.calculationPreview, "5")
            XCTAssertEqual(model.historySearch("2+3").count, 1)
        }
        XCTAssertEqual(try store.load().count, 1)
    }

    func testAsyncSubmissionIsSavedOnceAndFailureIsNotSaved() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousFactorial: { _ in
                try await Task.sleep(for: .milliseconds(30)); return "51090942171709440000"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)), historyStore: store)
        }
        await MainActor.run {
            for key in ["2", "1", "n!", "="] { model.sendKey(key) }
            XCTAssertEqual(model.historyRevision, 0)
        }
        await waitForCalculationState { model.historyRevision == 1 }
        XCTAssertEqual(try store.load().map(\.result), ["51090942171709440000"])
        await MainActor.run {
            XCTAssertEqual(model.historyRevision, 1)
            for key in ["AC", "1", "/", "0", "="] { model.sendKey(key) }
            XCTAssertEqual(model.historyRevision, 1)
        }
        XCTAssertEqual(try store.load().count, 1)
    }

    func testStaleAsyncResultIsNotSaved() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousFactorial: { _ in
                try? await Task.sleep(for: .milliseconds(40)); return "stale"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)), historyStore: store)
        }
        await MainActor.run { for key in ["2", "1", "n!", "=", "AC", "2"] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(try store.load().isEmpty)
        await MainActor.run { XCTAssertEqual(model.calculationPreview, "2") }
    }

    func testRestoreResetsCursorRestoresModeAndCanUndo() async throws {
        let snapshot = EditorSnapshot(expression: [.number("7")], cursor: Cursor(path: [CursorPath(atom: 99, slot: .body)], position: 99))
        let entry = CalculationHistoryEntry(snapshot: snapshot, formulaText: "7", result: "7", angleUnit: "RAD", displayPrecision: 25)
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            model.sendKey("1")
            model.restoreHistory(entry)
            XCTAssertEqual(model.snapshot.expression, [.number("7")])
            XCTAssertEqual(model.snapshot.cursor, Cursor(position: 1))
            XCTAssertEqual(model.angleUnit, .rad)
            XCTAssertEqual(model.displayPrecision, 25)
            model.sendKey("undo")
            XCTAssertEqual(model.snapshot.expression, [.number("1")])
        }
    }

    func testRestoredHistoryDiagnosticsUseRestoredAngleMode() async throws {
        let snapshot = EditorSnapshot(expression: [.function("tan", [.number("90")], close: .real)], cursor: Cursor())
        let degrees = CalculationHistoryEntry(snapshot: snapshot, formulaText: "tan(90)", result: "undefined", angleUnit: "DEG", displayPrecision: 10)
        let radians = CalculationHistoryEntry(snapshot: snapshot, formulaText: "tan(90)", result: "value", angleUnit: "RAD", displayPrecision: 10)
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            model.restoreHistory(radians)
            XCTAssertEqual(model.angleUnit, .rad)
            XCTAssertFalse(model.diagnostics.contains { $0.kind == .invalidDomain })
            model.restoreHistory(degrees)
            XCTAssertEqual(model.angleUnit, .deg)
            XCTAssertTrue(model.diagnostics.contains { $0.kind == .invalidDomain })
            model.restoreHistory(radians)
            XCTAssertFalse(model.diagnostics.contains { $0.kind == .invalidDomain })
        }
    }

    func testSaveFailureDoesNotHideCalculation() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let blocker = root.appendingPathComponent("blocker")
        try Data("preserve".utf8).write(to: blocker)
        let store = CalculationHistoryStore(fileURL: blocker.appendingPathComponent("history.json"))
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            for key in ["1", "+", "1", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "2")
            XCTAssertNotNil(model.historyError)
        }
        XCTAssertEqual(try Data(contentsOf: blocker), Data("preserve".utf8))
    }

    func testFailedSaveRetriesBeforeLaterSubmission() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let blocker = root.appendingPathComponent("blocker")
        try Data("preserve".utf8).write(to: blocker)
        let store = CalculationHistoryStore(fileURL: blocker.appendingPathComponent("history.json"))
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run {
            for key in ["1", "+", "1", "="] { model.sendKey(key) }
            XCTAssertEqual(model.historyError, "历史保存失败")
            XCTAssertEqual(model.pendingHistoryCount, 1)
            XCTAssertTrue(model.historySearch("").isEmpty)
            XCTAssertEqual(model.historyError, "历史保存失败")
            XCTAssertTrue(model.deleteHistory(id: UUID()))
            XCTAssertEqual(model.historyError, "历史保存失败")
        }
        try FileManager.default.removeItem(at: blocker)
        await MainActor.run {
            for key in ["AC", "3", "="] { model.sendKey(key) }
            XCTAssertNil(model.historyError)
            XCTAssertEqual(model.pendingHistoryCount, 0)
            XCTAssertTrue(model.retryPendingHistorySaves())
            model.sendKey("AC")
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "3")
        }
        XCTAssertEqual(try store.load().map(\.result), ["3", "2"])
    }

    func testManualHistoryRetryAfterStorageRecovers() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let blocker = root.appendingPathComponent("blocker")
        try Data("preserve".utf8).write(to: blocker)
        let store = CalculationHistoryStore(fileURL: blocker.appendingPathComponent("history.json"))
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run {
            for key in ["2", "=", "AC", "4", "="] { model.sendKey(key) }
            XCTAssertEqual(model.pendingHistoryCount, 2)
            XCTAssertEqual(model.pendingHistoryNotice, "2 条记录等待确认保存，退出应用后可能无法恢复。")
            XCTAssertFalse(model.retryPendingHistorySaves())
        }
        try FileManager.default.removeItem(at: blocker)
        await MainActor.run {
            XCTAssertTrue(model.retryPendingHistorySaves())
            XCTAssertEqual(model.pendingHistoryCount, 0)
            XCTAssertNil(model.pendingHistoryNotice)
            XCTAssertNil(model.historyError)
            XCTAssertTrue(model.retryPendingHistorySaves())
            model.sendKey("AC")
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "4")
        }
        XCTAssertEqual(try store.load().map(\.result), ["4", "2"])
    }

    func testRetryAfterUncertainWriteDoesNotDuplicateHistory() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let disk = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let store = UncertainHistoryStore(base: disk)
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            for key in ["2", "="] { model.sendKey(key) }
            XCTAssertEqual(model.pendingHistoryCount, 1)
            XCTAssertTrue(model.retryPendingHistorySaves())
            XCTAssertNil(model.historyError)
        }
        XCTAssertEqual(try disk.load().map(\.result), ["2"])
    }

    func testDeletingAnUncertainWriteDoesNotResurrectIt() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let disk = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let store = UncertainHistoryStore(base: disk)
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run { for key in ["2", "="] { model.sendKey(key) } }
        let id = try XCTUnwrap(disk.load().first?.id)
        await MainActor.run {
            XCTAssertTrue(model.deleteHistory(id: id))
            XCTAssertEqual(model.pendingHistoryCount, 0)
            XCTAssertTrue(model.retryPendingHistorySaves())
        }
        XCTAssertTrue(try disk.load().isEmpty)
    }

    func testReplicaRetryOfUncertainWriteDoesNotDuplicate() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let replica = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("replica.json"), deviceID: UUID())
        let store = UncertainHistoryStore(base: replica)
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            for key in ["2", "="] { model.sendKey(key) }
            XCTAssertEqual(model.pendingHistoryCount, 1)
            XCTAssertTrue(model.retryPendingHistorySaves())
            XCTAssertEqual(model.pendingHistoryCount, 0)
        }
        XCTAssertEqual(try replica.load().map(\.result), ["2"])
        XCTAssertEqual(try replica.snapshot().count, 1)
    }

    func testReplicaDeleteAfterUncertainWritePropagatesTombstone() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let replica = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("a.json"), deviceID: UUID())
        let peer = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("b.json"), deviceID: UUID())
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: UncertainHistoryStore(base: replica)) }
        await MainActor.run { for key in ["2", "="] { model.sendKey(key) } }
        try peer.merge(replica.snapshot())
        let id = try XCTUnwrap(peer.load().first?.id)
        await MainActor.run {
            XCTAssertTrue(model.deleteHistory(id: id))
            XCTAssertEqual(model.pendingHistoryCount, 0)
            XCTAssertTrue(model.retryPendingHistorySaves())
        }
        try peer.merge(replica.snapshot())
        XCTAssertTrue(try peer.load().isEmpty)
        XCTAssertEqual(try peer.snapshot().filter { $0.entry == nil }.count, 1)
    }
}

private final class UncertainHistoryStore: CalculationHistoryAccess, @unchecked Sendable {
    enum SimulatedFailure: Error { case responseLost }
    let base: any CalculationHistoryAccess
    private let lock = NSLock()
    private var failOnce = true
    init(base: any CalculationHistoryAccess) { self.base = base }
    func load() throws -> [CalculationHistoryEntry] { try base.load() }
    func search(_ query: String) throws -> [CalculationHistoryEntry] { try base.search(query) }
    func delete(id: UUID) throws { try base.delete(id: id) }
    func append(_ entry: CalculationHistoryEntry) throws {
        try base.append(entry)
        let shouldFail = lock.withLock { let value = failOnce; failOnce = false; return value }
        if shouldFail { throw SimulatedFailure.responseLost }
    }
}
