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

final class HistorySyncOfflineRetryIntegrationTests: XCTestCase {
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
