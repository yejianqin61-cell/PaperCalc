import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

private actor IntegrationHistoryTransport: HistorySyncTransport {
    private var records: [HistorySyncRecord] = []
    func exchange(_ incoming: [HistorySyncRecord]) async throws -> [HistorySyncRecord] {
        records = try HistorySyncMerge.merge(records, incoming)
        return records
    }
}

final class HistorySyncCalculatorIntegrationTests: XCTestCase {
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
        let prepared = try HistorySyncBootstrap.prepare(legacyURL: legacyURL, identityURL: identityURL, replicaURL: firstURL)
        let first = prepared.store
        let firstID = try HistorySyncDeviceIdentity(fileURL: identityURL).loadOrCreate()
        let second = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("second.json"), deviceID: secondID)
        XCTAssertEqual(prepared.imported.imported, 1)
        XCTAssertEqual(try Data(contentsOf: legacyURL), original)
        let remote = IntegrationHistoryTransport()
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
        let reopened = HistorySyncReplicaStore(fileURL: firstURL, deviceID: firstID)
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
