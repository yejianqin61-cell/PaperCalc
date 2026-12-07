import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

private actor FaultInjectingHistoryTransport: HistorySyncTransport {
    enum Failure: Error { case offline }
    private let downstream: any HistorySyncTransport
    private var offline = false
    private var failAfterNextCommit = false

    init(_ downstream: any HistorySyncTransport) { self.downstream = downstream }
    func setOffline(_ value: Bool) { offline = value }
    func loseNextAcknowledgement() { failAfterNextCommit = true }

    func exchange(_ records: [HistorySyncRecord]) async throws -> [HistorySyncRecord] {
        if offline { throw Failure.offline }
        let result = try await downstream.exchange(records)
        if failAfterNextCommit {
            failAfterNextCommit = false
            throw Failure.offline
        }
        return result
    }
}

private final class FailingReplicaWrites: CalculationHistoryAccess, @unchecked Sendable {
    enum Failure: Error { case unavailable }
    private let lock = NSLock()
    private var failing = true
    private var remainingWrites: Int?
    private var failReads = false
    private let failReadsAfterWrite: Bool
    private let replica: HistorySyncReplicaStore
    init(_ replica: HistorySyncReplicaStore, failReadsAfterWrite: Bool = false) {
        self.replica = replica
        self.failReadsAfterWrite = failReadsAfterWrite
    }
    func allowWrites() { lock.withLock { failing = false } }
    func allowWrites(_ count: Int) { lock.withLock { failing = false; remainingWrites = count } }
    func load() throws -> [CalculationHistoryEntry] {
        if lock.withLock({ failReads }) { throw Failure.unavailable }
        return try replica.load()
    }
    func search(_ query: String) throws -> [CalculationHistoryEntry] { try replica.search(query) }
    func delete(id: UUID) throws { try replica.delete(id: id) }
    func append(_ entry: CalculationHistoryEntry) throws {
        let allowed = lock.withLock {
            guard !failing else { return false }
            if let remainingWrites {
                guard remainingWrites > 0 else { return false }
                self.remainingWrites = remainingWrites - 1
            }
            return true
        }
        guard allowed else { throw Failure.unavailable }
        try replica.append(entry)
        if failReadsAfterWrite { lock.withLock { failReads = true } }
    }
}

final class HistorySyncOfflineRetryIntegrationTests: XCTestCase {
    func testPartialRetryAlsoReportsReadFailure() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let replica = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("history.json"), deviceID: UUID())
        let store = FailingReplicaWrites(replica, failReadsAfterWrite: true)
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run { for key in ["3", "=", "AC", "4", "="] { model.sendKey(key) } }
        store.allowWrites(1)
        await MainActor.run {
            XCTAssertFalse(model.retryPendingHistorySaves())
            XCTAssertEqual(model.pendingHistoryCount, 1)
            XCTAssertEqual(model.historyError, "历史保存失败；历史读取失败")
            model.sendKey("AC")
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "3")
        }
        XCTAssertEqual(try replica.load().map(\.result), ["3"])
    }

    func testPartialRetryRefreshesAnswerAndPreservesRemainingWrite() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let replica = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("history.json"), deviceID: UUID())
        let store = FailingReplicaWrites(replica)
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run {
            for key in ["3", "=", "AC", "4", "="] { model.sendKey(key) }
            XCTAssertEqual(model.pendingHistoryCount, 2)
        }
        let external = CalculationHistoryEntry(createdAt: Date(timeIntervalSince1970: 4_000_000_000), snapshot: EditorSnapshot(expression: [.number("7")], cursor: Cursor()), formulaText: "7", result: "7", angleUnit: "DEG", displayPrecision: 10)
        try replica.append(external)
        store.allowWrites(1)
        await MainActor.run {
            XCTAssertFalse(model.retryPendingHistorySaves())
            XCTAssertEqual(model.pendingHistoryCount, 1)
            XCTAssertNotNil(model.historyError)
            model.sendKey("AC")
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "7")
        }
        XCTAssertEqual(try replica.load().map(\.result), ["7", "3"])
    }

    func testReadFailureAfterSuccessfulSaveKeepsSavedAnswerAndReportsError() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let replica = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("history.json"), deviceID: UUID())
        let store = FailingReplicaWrites(replica, failReadsAfterWrite: true)
        store.allowWrites()
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run {
            for key in ["3", "="] { model.sendKey(key) }
            XCTAssertEqual(model.pendingHistoryCount, 0)
            XCTAssertEqual(model.historyError, "历史读取失败")
            model.sendKey("AC")
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "3")
        }
        XCTAssertEqual(try replica.load().map(\.result), ["3"])
    }

    func testRetryKeepsAnswerConsistentWithNewerMergedHistory() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let replica = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("history.json"), deviceID: UUID())
        let store = FailingReplicaWrites(replica)
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run {
            for key in ["3", "="] { model.sendKey(key) }
            XCTAssertEqual(model.pendingHistoryCount, 1)
        }
        let external = CalculationHistoryEntry(createdAt: Date(timeIntervalSince1970: 4_000_000_000), snapshot: EditorSnapshot(expression: [.number("7")], cursor: Cursor()), formulaText: "7", result: "7", angleUnit: "DEG", displayPrecision: 10)
        try replica.append(external)
        store.allowWrites()
        await MainActor.run {
            XCTAssertTrue(model.retryPendingHistorySaves())
            XCTAssertEqual(model.pendingHistoryCount, 0)
            model.sendKey("AC")
            model.sendKey("ANS")
            XCTAssertEqual(model.calculationPreview, "7")
        }
        let reopened = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: replica) }
        await MainActor.run {
            reopened.sendKey("ANS")
            XCTAssertEqual(reopened.calculationPreview, "7")
        }
        XCTAssertEqual(try replica.load().map(\.result), ["7", "3"])
    }

    func testOfflineDeleteAndAddConvergeAfterRetriesAndLostAcknowledgement() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let first = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("a.json"), deviceID: UUID())
        let second = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("b.json"), deviceID: UUID())
        let backend = try HistorySyncFileCASBackend(fileURL: root.appendingPathComponent("remote.json"))
        let transport = FaultInjectingHistoryTransport(try HistorySyncCASTransport(backend: backend))
        let runnerA = try HistorySyncRetryRunner(coordinator: HistorySyncCoordinator(store: first, transport: transport), retryDelay: .zero) { $0 is FaultInjectingHistoryTransport.Failure }
        let runnerB = try HistorySyncRetryRunner(coordinator: HistorySyncCoordinator(store: second, transport: transport), retryDelay: .zero) { $0 is FaultInjectingHistoryTransport.Failure }
        let modelA = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: first) }
        let modelB = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: second) }
        await MainActor.run { for key in ["1", "+", "1", "="] { modelA.sendKey(key) } }
        _ = try await runnerA.synchronize()
        _ = try await runnerB.synchronize()
        let oldID = try XCTUnwrap(first.load().first?.id)

        await transport.setOffline(true)
        let deleted = await MainActor.run { modelA.deleteHistory(id: oldID) }
        XCTAssertTrue(deleted)
        await MainActor.run { for key in ["7", "="] { modelB.sendKey(key) } }
        do { _ = try await runnerA.synchronize(); XCTFail("expected offline failure") }
        catch FaultInjectingHistoryTransport.Failure.offline { }
        do { _ = try await runnerB.synchronize(); XCTFail("expected offline failure") }
        catch FaultInjectingHistoryTransport.Failure.offline { }
        XCTAssertNil(try first.snapshot().first(where: { $0.id == oldID })?.entry)
        XCTAssertEqual(try second.load().map(\.result).sorted(), ["2", "7"])

        await transport.setOffline(false)
        await transport.loseNextAcknowledgement()
        let retried = try await runnerA.synchronize()
        XCTAssertEqual(retried.attempts, 2)
        _ = try await runnerB.synchronize()
        _ = try await runnerA.synchronize()
        XCTAssertEqual(try first.snapshot(), try second.snapshot())
        XCTAssertEqual(try first.load().map(\.result), ["7"])
        XCTAssertEqual(try second.load().map(\.result), ["7"])
        XCTAssertNil(try XCTUnwrap(first.snapshot().first(where: { $0.id == oldID })).entry)
        _ = try await runnerB.synchronize()
        XCTAssertEqual(try first.snapshot(), try second.snapshot())
        await MainActor.run {
            let revision = modelA.historyRevision
            XCTAssertTrue(modelA.refreshExternalHistory())
            XCTAssertEqual(modelA.historyRevision, revision + 1)
            modelA.sendKey("AC")
            modelA.sendKey("ANS")
            XCTAssertEqual(modelA.calculationPreview, "7")
        }
        try Data("invalid archive".utf8).write(to: root.appendingPathComponent("a.json"))
        await MainActor.run {
            let revision = modelA.historyRevision
            XCTAssertFalse(modelA.refreshExternalHistory())
            XCTAssertEqual(modelA.historyRevision, revision)
            XCTAssertNotNil(modelA.historyError)
            modelA.sendKey("AC")
            modelA.sendKey("ANS")
            XCTAssertEqual(modelA.calculationPreview, "7")
        }
    }
}
