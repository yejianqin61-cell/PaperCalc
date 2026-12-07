import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

private actor IntegrationAccount: HistorySyncAccountProvider {
    private var value: String?
    init(_ value: String?) { self.value = value }
    func set(_ value: String?) { self.value = value }
    func currentAccountIdentifier() async throws -> String? { value }
}

private actor IntegrationRemote {
    enum Failure: Error { case acknowledgementLost }
    private var revision: Int?
    private var records: [HistorySyncRecord] = []
    private var operations = 0
    private var loseAcknowledgement = false
    func loseNextAcknowledgement() { loseAcknowledgement = true }
    func read() -> HistorySyncCASSnapshot {
        operations += 1
        return HistorySyncCASSnapshot(revision: revision.map(String.init), records: records)
    }
    func write(expected: String?, records: [HistorySyncRecord]) throws -> Bool {
        operations += 1
        guard revision.map(String.init) == expected else { return false }
        self.records = records
        revision = (revision ?? 0) + 1
        if loseAcknowledgement { loseAcknowledgement = false; throw Failure.acknowledgementLost }
        return true
    }
    func count() -> Int { operations }
}

private struct IntegrationBackend: HistorySyncAccountBoundCASBackend {
    let boundAccountIdentifier: String
    let remote: IntegrationRemote
    func read() async throws -> HistorySyncCASSnapshot { await remote.read() }
    func compareAndSwap(expectedRevision: String?, records: [HistorySyncRecord]) async throws -> Bool {
        try await remote.write(expected: expectedRevision, records: records)
    }
}

final class HistorySyncAccountSessionIntegrationTests: XCTestCase {
    func testTwoSessionsConvergeAfterOfflineChangesAccountSwitchAndLostAcknowledgement() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let replicaA = root.appendingPathComponent("a/replica.json"), bindingA = root.appendingPathComponent("a/binding.json")
        let replicaB = root.appendingPathComponent("b/replica.json"), bindingB = root.appendingPathComponent("b/binding.json")
        let deviceA = UUID(), deviceB = UUID()
        let seed = CalculationHistoryEntry(createdAt: Date(timeIntervalSince1970: 10), snapshot: EditorSnapshot(expression: [.number("5")], cursor: Cursor()), formulaText: "5", result: "5", angleUnit: "DEG", displayPrecision: 10)
        let initialA = HistorySyncReplicaStore(fileURL: replicaA, deviceID: deviceA)
        let initialB = HistorySyncReplicaStore(fileURL: replicaB, deviceID: deviceB)
        try initialA.append(seed)
        try initialB.merge(initialA.snapshot())
        try HistorySyncAccountBindingStore(bindingURL: bindingA, replicaURL: replicaA).initialize(accountIdentifier: "account-A")
        try HistorySyncAccountBindingStore(bindingURL: bindingB, replicaURL: replicaB).initialize(accountIdentifier: "account-A")
        let accountA = IntegrationAccount("account-A"), accountB = IntegrationAccount("account-A")
        let remoteA = IntegrationRemote(), remoteB = IntegrationRemote()
        let backendA = IntegrationBackend(boundAccountIdentifier: "account-A", remote: remoteA)
        let backendB = IntegrationBackend(boundAccountIdentifier: "account-B", remote: remoteB)
        let sessionA = try HistorySyncAccountSession.openExisting(replicaURL: replicaA, bindingURL: bindingA, deviceID: deviceA, provider: accountA, backend: backendA)
        let sessionB = try HistorySyncAccountSession.openExisting(replicaURL: replicaB, bindingURL: bindingB, deviceID: deviceB, provider: accountB, backend: backendA)
        let modelA = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: sessionA.store) }
        let modelB = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: sessionB.store) }
        _ = try await sessionA.coordinator.synchronize()
        _ = try await sessionB.coordinator.synchronize()
        await accountA.set(nil)
        await accountB.set(nil)
        await MainActor.run {
            XCTAssertTrue(modelA.deleteHistory(id: seed.id))
            for key in ["7", "="] { modelB.sendKey(key) }
            XCTAssertEqual(modelB.historySearch("").map(\.result), ["7", "5"])
        }
        let offlineA = try sessionA.store.snapshot(), offlineB = try sessionB.store.snapshot()
        do { _ = try await sessionA.coordinator.synchronize(); XCTFail("expected offline account") }
        catch HistorySyncAccountScopedBackend.Failure.accountUnavailable { }
        XCTAssertEqual(try sessionA.store.snapshot(), offlineA)
        await accountB.set("account-B")
        do { _ = try await sessionB.coordinator.synchronize(); XCTFail("expected account change") }
        catch HistorySyncAccountScopedBackend.Failure.accountChanged { }
        XCTAssertThrowsError(try HistorySyncAccountSession.openExisting(replicaURL: replicaB, bindingURL: bindingB, deviceID: deviceB, provider: accountB, backend: backendB)) {
            XCTAssertEqual($0 as? HistorySyncAccountBindingStore.Failure, .accountMismatch)
        }
        let otherAccountAccesses = await remoteB.count()
        XCTAssertEqual(otherAccountAccesses, 0)
        XCTAssertEqual(try sessionB.store.snapshot(), offlineB)
        await accountB.set("account-A")
        await remoteA.loseNextAcknowledgement()
        do { _ = try await sessionB.coordinator.synchronize(); XCTFail("expected lost acknowledgement") }
        catch IntegrationRemote.Failure.acknowledgementLost { }
        XCTAssertEqual(try sessionB.store.snapshot(), offlineB)
        _ = try await sessionB.coordinator.synchronize()
        await accountA.set("account-A")
        _ = try await sessionA.coordinator.synchronize()
        _ = try await sessionB.coordinator.synchronize()
        XCTAssertEqual(try sessionA.store.snapshot(), try sessionB.store.snapshot())
        XCTAssertEqual(try sessionA.store.load().map(\.result), ["7"])
        XCTAssertNil(try sessionA.store.snapshot().first(where: { $0.id == seed.id })?.entry)
        await MainActor.run {
            XCTAssertTrue(modelA.refreshExternalHistory())
            XCTAssertTrue(modelB.refreshExternalHistory())
            XCTAssertEqual(modelA.historySearch("").map(\.result), ["7"])
            XCTAssertEqual(modelB.historySearch("").map(\.result), ["7"])
            for model in [modelA, modelB] {
                model.sendKey("AC")
                model.sendKey("ANS")
                XCTAssertEqual(model.calculationPreview, "7")
            }
        }
    }
}
