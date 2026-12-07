import Foundation
import XCTest
@testable import MathEditorCore

private actor SessionAccount: HistorySyncAccountProvider {
    private var account: String?
    init(_ account: String?) { self.account = account }
    func set(_ value: String?) { account = value }
    func currentAccountIdentifier() async throws -> String? { account }
}

private actor SessionBackend: HistorySyncAccountBoundCASBackend {
    nonisolated let boundAccountIdentifier: String
    private var records: [HistorySyncRecord] = []
    private var revision: Int?
    private var accessCount = 0
    init(_ account: String) { boundAccountIdentifier = account }
    func read() async throws -> HistorySyncCASSnapshot {
        accessCount += 1
        return HistorySyncCASSnapshot(revision: revision.map(String.init), records: records)
    }
    func compareAndSwap(expectedRevision: String?, records: [HistorySyncRecord]) async throws -> Bool {
        accessCount += 1
        guard revision.map(String.init) == expectedRevision else { return false }
        self.records = records
        revision = (revision ?? 0) + 1
        return true
    }
    func accesses() -> Int { accessCount }
}

final class HistorySyncAccountSessionTests: XCTestCase {
    private func root() -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }
        return root
    }
    private func entry() -> CalculationHistoryEntry {
        CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number("7")], cursor: Cursor()), formulaText: "7", result: "7", angleUnit: "DEG", displayPrecision: 10)
    }
    func testOfflineLocalAccessAndLaterSync() async throws {
        let root = root(), replica = root.appendingPathComponent("replica.json"), binding = root.appendingPathComponent("binding.json")
        let device = UUID(), record = entry()
        try HistorySyncReplicaStore(fileURL: replica, deviceID: device).append(record)
        try HistorySyncAccountBindingStore(bindingURL: binding, replicaURL: replica).initialize(accountIdentifier: "A")
        let provider = SessionAccount(nil), backend = SessionBackend("A")
        let session = try HistorySyncAccountSession.openExisting(replicaURL: replica, bindingURL: binding, deviceID: device, provider: provider, backend: backend)
        XCTAssertEqual(try session.store.load(), [record])
        do { _ = try await session.coordinator.synchronize(); XCTFail("expected unavailable account") }
        catch HistorySyncAccountScopedBackend.Failure.accountUnavailable { }
        XCTAssertEqual(try session.store.load(), [record])
        let offlineAccesses = await backend.accesses()
        XCTAssertEqual(offlineAccesses, 0)
        await provider.set("A")
        let result = try await session.coordinator.synchronize()
        XCTAssertFalse(result.needsAnotherSync)
        let remote = try await backend.read()
        XCTAssertEqual(remote.records, try session.store.snapshot())
    }
    func testWrongAccountAndMissingStateNeverReachBackend() async throws {
        let root = root(), replica = root.appendingPathComponent("replica.json"), binding = root.appendingPathComponent("binding.json")
        let device = UUID(), provider = SessionAccount("A"), backendA = SessionBackend("A"), backendB = SessionBackend("B")
        try HistorySyncReplicaStore(fileURL: replica, deviceID: device).append(entry())
        let original = try Data(contentsOf: replica)
        let binder = try HistorySyncAccountBindingStore(bindingURL: binding, replicaURL: replica)
        XCTAssertThrowsError(try HistorySyncAccountSession.openExisting(replicaURL: replica, bindingURL: binding, deviceID: device, provider: provider, backend: backendA)) {
            XCTAssertEqual($0 as? HistorySyncAccountBindingStore.Failure, .notInitialized)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: binding.path))
        try binder.initialize(accountIdentifier: "A")
        let bindingBytes = try Data(contentsOf: binding)
        XCTAssertThrowsError(try HistorySyncAccountSession.openExisting(replicaURL: replica, bindingURL: binding, deviceID: device, provider: provider, backend: backendB)) {
            XCTAssertEqual($0 as? HistorySyncAccountBindingStore.Failure, .accountMismatch)
        }
        XCTAssertThrowsError(try HistorySyncAccountSession.openExisting(replicaURL: replica, bindingURL: binding, deviceID: UUID(), provider: provider, backend: backendA)) {
            XCTAssertEqual($0 as? HistorySyncReplicaStore.Failure, .deviceMismatch)
        }
        XCTAssertEqual(try Data(contentsOf: binding), bindingBytes)
        XCTAssertEqual(try Data(contentsOf: replica), original)
        let accessesA = await backendA.accesses(), accessesB = await backendB.accesses()
        XCTAssertEqual(accessesA, 0)
        XCTAssertEqual(accessesB, 0)
        try FileManager.default.removeItem(at: replica)
        XCTAssertThrowsError(try HistorySyncAccountSession.openExisting(replicaURL: replica, bindingURL: binding, deviceID: device, provider: provider, backend: backendA)) {
            XCTAssertEqual($0 as? HistorySyncAccountSession.Failure, .missingReplica)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: replica.path))
        XCTAssertEqual(try Data(contentsOf: binding), bindingBytes)
    }
}
