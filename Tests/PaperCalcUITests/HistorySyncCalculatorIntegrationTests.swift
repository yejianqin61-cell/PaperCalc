import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class HistorySyncCalculatorIntegrationTests: XCTestCase {
    func testJournaledCalculatorReplicasConvergeAfterOfflineDeleteAndAdd() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let first = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("a.json"), deviceID: UUID())
        let second = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("b.json"), deviceID: UUID())
        let storeA = JournaledHistoryStore(journal: PendingHistoryJournal(fileURL: root.appendingPathComponent("a-pending.json")), destination: first)
        let storeB = JournaledHistoryStore(journal: PendingHistoryJournal(fileURL: root.appendingPathComponent("b-pending.json")), destination: second)
        let backend = try HistorySyncFileCASBackend(fileURL: root.appendingPathComponent("remote.json"))
        let transport = try HistorySyncCASTransport(backend: backend)
        let syncA = HistorySyncCoordinator(store: first, transport: transport)
        let syncB = HistorySyncCoordinator(store: second, transport: transport)
        let modelA = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: storeA) }
        await MainActor.run { for key in ["1", "+", "1", "="] { modelA.sendKey(key) } }
        _ = try await syncA.synchronize()
        _ = try await syncB.synchronize()
        let modelB = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: storeB) }
        await MainActor.run {
            modelB.sendKey("ANS")
            XCTAssertEqual(modelB.calculationPreview, "2")
            for key in ["AC", "7", "="] { modelB.sendKey(key) }
        }
        let oldID = try XCTUnwrap(first.load().first?.id)
        await MainActor.run { XCTAssertTrue(modelA.deleteHistory(id: oldID)) }
        _ = try await syncB.synchronize()
        _ = try await syncA.synchronize()
        _ = try await syncB.synchronize()
        XCTAssertEqual(try first.snapshot(), try second.snapshot())
        XCTAssertEqual(try storeA.load().map(\.result), ["7"])
        XCTAssertEqual(try storeB.load().map(\.result), ["7"])
        let deleted = try XCTUnwrap(first.snapshot().first(where: { $0.id == oldID }))
        XCTAssertNil(deleted.entry)
        await MainActor.run { XCTAssertEqual(modelB.historySearch("7").map(\.result), ["7"]) }
    }
    func testLegacyCalculatorHistoryAcrossSimulatedReplicas() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let legacyURL = root.appendingPathComponent("legacy.json")
        let legacy = CalculationHistoryStore(fileURL: legacyURL)
        let oldModel = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: legacy) }
        await MainActor.run { for key in ["2", "+", "3", "="] { oldModel.sendKey(key) } }
        let original = try Data(contentsOf: legacyURL)
        let secondID = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
        let firstURL = root.appendingPathComponent("first.json")
        let identityURL = root.appendingPathComponent("identity.json")
        let activation = HistorySyncActivation(legacyURL: legacyURL, identityURL: identityURL, replicaURL: firstURL, markerURL: root.appendingPathComponent("activated.json"))
        let first = try activation.activateAfterQuiescingLegacyWrites()
        let second = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("second.json"), deviceID: secondID)
        XCTAssertEqual(try first.load().count, 1)
        XCTAssertEqual(try Data(contentsOf: legacyURL), original)
        let backend = try HistorySyncFileCASBackend(fileURL: root.appendingPathComponent("remote.json"))
        let remote = try HistorySyncCASTransport(backend: backend)
        let firstSync = HistorySyncCoordinator(store: first, transport: remote)
        let secondSync = HistorySyncCoordinator(store: second, transport: remote)
        let firstModel = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: first) }
        let secondModel = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: second) }
        _ = try await firstSync.synchronize()
        _ = try await secondSync.synchronize()
        let importedHistory = await MainActor.run { secondModel.historySearch("2+3") }
        XCTAssertEqual(importedHistory.map(\.result), ["5"])
        await MainActor.run {
            secondModel.restoreHistory(importedHistory[0])
            XCTAssertEqual(secondModel.calculationPreview, "5")
        }
        let removed = await MainActor.run { secondModel.deleteHistory(id: importedHistory[0].id) }
        XCTAssertTrue(removed)
        _ = try await secondSync.synchronize()
        _ = try await firstSync.synchronize()
        let afterDelete = await MainActor.run { firstModel.historySearch("2+3") }
        XCTAssertTrue(afterDelete.isEmpty)
        let reopened = try activation.reopen()
        XCTAssertNil(try reopened.snapshot().first?.entry)
        await MainActor.run { for key in ["AC", "7", "="] { firstModel.sendKey(key) } }
        _ = try await firstSync.synchronize()
        _ = try await secondSync.synchronize()
        let newHistory = await MainActor.run { secondModel.historySearch("7") }
        XCTAssertEqual(newHistory.map(\.result), ["7"])
        XCTAssertEqual(try first.snapshot(), try second.snapshot())
        XCTAssertEqual(try Data(contentsOf: legacyURL), original)
    }
}
