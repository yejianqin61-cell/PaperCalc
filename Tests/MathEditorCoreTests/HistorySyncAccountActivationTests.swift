import Foundation
import XCTest
@testable import MathEditorCore

private actor ActivationAccount: HistorySyncAccountProvider {
    private var current: String?
    private var sequence: [String?] = []
    init(_ current: String?) { self.current = current }
    func set(_ current: String?) { self.current = current; sequence = [] }
    func useSequence(_ sequence: [String?]) { self.sequence = sequence }
    func currentAccountIdentifier() async throws -> String? {
        if !sequence.isEmpty { current = sequence.removeFirst() }
        return current
    }
}

private actor ActivationBackend: HistorySyncAccountBoundCASBackend {
    nonisolated let boundAccountIdentifier: String
    private var calls = 0
    init(_ account: String) { boundAccountIdentifier = account }
    func read() async throws -> HistorySyncCASSnapshot { calls += 1; return .init(revision: nil, records: []) }
    func compareAndSwap(expectedRevision: String?, records: [HistorySyncRecord]) async throws -> Bool { calls += 1; return true }
    func count() -> Int { calls }
}

final class HistorySyncAccountActivationTests: XCTestCase {
    private func root() -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }
        return root
    }
    private func entry() -> CalculationHistoryEntry {
        CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number("5")], cursor: Cursor()), formulaText: "5", result: "5", angleUnit: "DEG", displayPrecision: 10)
    }
    private func activation(_ root: URL, provider: any HistorySyncAccountProvider, backend: any HistorySyncAccountBoundCASBackend, binding: URL? = nil) -> HistorySyncAccountActivation {
        HistorySyncAccountActivation(legacyURL: root.appendingPathComponent("legacy.json"), identityURL: root.appendingPathComponent("identity.json"), replicaURL: root.appendingPathComponent("replica.json"), markerURL: root.appendingPathComponent("marker.json"), bindingURL: binding ?? root.appendingPathComponent("binding.json"), provider: provider, backend: backend)
    }
    func testUnavailableAccountDoesNotMigrateOrContactBackend() async throws {
        let root = root(), legacy = root.appendingPathComponent("legacy.json")
        try CalculationHistoryStore(fileURL: legacy).append(entry())
        let original = try Data(contentsOf: legacy)
        let account = ActivationAccount(nil), backend = ActivationBackend("A")
        let operation = activation(root, provider: account, backend: backend)
        do { _ = try await operation.activateAfterQuiescingLegacyWrites(); XCTFail("expected unavailable") }
        catch HistorySyncAccountScopedBackend.Failure.accountUnavailable { }
        XCTAssertEqual(try Data(contentsOf: legacy), original)
        for name in ["identity.json", "replica.json", "marker.json", "binding.json"] {
            XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent(name).path))
        }
        let count = await backend.count()
        XCTAssertEqual(count, 0)
    }
    func testActivationReopensButDoesNotRebindWrongOrMissingAccount() async throws {
        let root = root(), legacy = root.appendingPathComponent("legacy.json"), binding = root.appendingPathComponent("binding.json")
        let record = entry()
        try CalculationHistoryStore(fileURL: legacy).append(record)
        let original = try Data(contentsOf: legacy)
        let account = ActivationAccount("A"), backend = ActivationBackend("A")
        let operation = activation(root, provider: account, backend: backend)
        let session = try await operation.activateAfterQuiescingLegacyWrites()
        XCTAssertEqual(try session.store.load(), [record])
        let reopened = try await operation.activateAfterQuiescingLegacyWrites()
        XCTAssertEqual(try reopened.store.load(), [record])
        let bindingBytes = try Data(contentsOf: binding)
        await account.set("B")
        let other = ActivationBackend("B")
        do { _ = try await activation(root, provider: account, backend: other).activateAfterQuiescingLegacyWrites(); XCTFail("expected mismatch") }
        catch HistorySyncAccountBindingStore.Failure.accountMismatch { }
        XCTAssertEqual(try Data(contentsOf: binding), bindingBytes)
        XCTAssertEqual(try Data(contentsOf: legacy), original)
        try FileManager.default.removeItem(at: binding)
        await account.set("A")
        do { _ = try await operation.activateAfterQuiescingLegacyWrites(); XCTFail("expected missing binding") }
        catch HistorySyncAccountBindingStore.Failure.notInitialized { }
        XCTAssertFalse(FileManager.default.fileExists(atPath: binding.path))
        XCTAssertEqual(try session.store.load(), [record])
        let firstCount = await backend.count(), secondCount = await other.count()
        XCTAssertEqual(firstCount, 0)
        XCTAssertEqual(secondCount, 0)
    }
    func testAccountChangeAfterMigrationLeavesRetryableLocalState() async throws {
        let root = root(), legacy = root.appendingPathComponent("legacy.json")
        let record = entry()
        try CalculationHistoryStore(fileURL: legacy).append(record)
        let account = ActivationAccount("A"), backend = ActivationBackend("A")
        await account.useSequence(["A", "B"])
        let operation = activation(root, provider: account, backend: backend)
        do { _ = try await operation.activateAfterQuiescingLegacyWrites(); XCTFail("expected changed account") }
        catch HistorySyncAccountScopedBackend.Failure.accountChanged { }
        XCTAssertTrue(FileManager.default.fileExists(atPath: root.appendingPathComponent("marker.json").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: root.appendingPathComponent("binding.json").path))
        await account.set("A")
        let session = try await operation.activateAfterQuiescingLegacyWrites()
        XCTAssertEqual(try session.store.load(), [record])
        let count = await backend.count()
        XCTAssertEqual(count, 0)
    }
    func testPendingIntentRecoversAfterMarkerButRejectsOtherAccount() async throws {
        let root = root(), legacy = root.appendingPathComponent("legacy.json"), replica = root.appendingPathComponent("replica.json")
        let marker = root.appendingPathComponent("marker.json"), binding = root.appendingPathComponent("binding.json")
        let intentURL = marker.appendingPathExtension("account-intent")
        let record = entry()
        try CalculationHistoryStore(fileURL: legacy).append(record)
        let original = try Data(contentsOf: legacy)
        let intent: [String: Any] = ["version": 1, "account": "A", "replicaPath": replica.standardizedFileURL.resolvingSymlinksInPath().path, "completed": false]
        let bytes = try JSONSerialization.data(withJSONObject: intent)
        try bytes.write(to: intentURL, options: .atomic)
        _ = try HistorySyncActivation(legacyURL: legacy, identityURL: root.appendingPathComponent("identity.json"), replicaURL: replica, markerURL: marker).activateAfterQuiescingLegacyWrites()
        XCTAssertFalse(FileManager.default.fileExists(atPath: binding.path))
        let provider = ActivationAccount("B"), backendB = ActivationBackend("B")
        do { _ = try await activation(root, provider: provider, backend: backendB).activateAfterQuiescingLegacyWrites(); XCTFail("expected account mismatch") }
        catch HistorySyncAccountBindingStore.Failure.accountMismatch { }
        XCTAssertEqual(try Data(contentsOf: intentURL), bytes)
        XCTAssertFalse(FileManager.default.fileExists(atPath: binding.path))
        await provider.set("A")
        let backendA = ActivationBackend("A")
        let operation = activation(root, provider: provider, backend: backendA)
        let session = try await operation.activateAfterQuiescingLegacyWrites()
        XCTAssertEqual(try session.store.load(), [record])
        let completed = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: intentURL)) as? [String: Any])
        XCTAssertEqual(completed["completed"] as? Bool, true)
        let reopened = try await operation.activateAfterQuiescingLegacyWrites()
        XCTAssertEqual(try reopened.store.load(), [record])
        XCTAssertEqual(try Data(contentsOf: legacy), original)
        let aCount = await backendA.count(), bCount = await backendB.count()
        XCTAssertEqual(aCount, 0)
        XCTAssertEqual(bCount, 0)
    }

    func testCompletedIntentWithMissingMarkerAndCorruptIntentFailClosed() async throws {
        let root = root(), legacy = root.appendingPathComponent("legacy.json"), marker = root.appendingPathComponent("marker.json")
        let intentURL = marker.appendingPathExtension("account-intent")
        let record = entry()
        try CalculationHistoryStore(fileURL: legacy).append(record)
        let provider = ActivationAccount("A"), backend = ActivationBackend("A")
        let operation = activation(root, provider: provider, backend: backend)
        let session = try await operation.activateAfterQuiescingLegacyWrites()
        let replica = root.appendingPathComponent("replica.json"), binding = root.appendingPathComponent("binding.json")
        let replicaBytes = try Data(contentsOf: replica), bindingBytes = try Data(contentsOf: binding)
        try FileManager.default.removeItem(at: marker)
        do { _ = try await operation.activateAfterQuiescingLegacyWrites(); XCTFail("expected missing activated state") }
        catch HistorySyncAccountActivation.Failure.missingActivatedState { }
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker.path))
        XCTAssertEqual(try Data(contentsOf: replica), replicaBytes)
        XCTAssertEqual(try Data(contentsOf: binding), bindingBytes)
        let corrupt = Data("{\"version\":99}".utf8)
        try corrupt.write(to: intentURL, options: .atomic)
        do { _ = try await operation.activateAfterQuiescingLegacyWrites(); XCTFail("expected unsupported intent") }
        catch HistorySyncAccountActivation.Failure.unsupportedIntentVersion(99) { }
        XCTAssertEqual(try Data(contentsOf: intentURL), corrupt)
        XCTAssertEqual(try session.store.load(), [record])
    }

    func testExistingBindingAndMarkerWithoutIntentReopensButMissingMarkerDoesNotRecreate() async throws {
        let root = root(), legacy = root.appendingPathComponent("legacy.json"), replica = root.appendingPathComponent("replica.json")
        let identity = root.appendingPathComponent("identity.json"), marker = root.appendingPathComponent("marker.json"), binding = root.appendingPathComponent("binding.json")
        let record = entry()
        try CalculationHistoryStore(fileURL: legacy).append(record)
        _ = try HistorySyncActivation(legacyURL: legacy, identityURL: identity, replicaURL: replica, markerURL: marker).activateAfterQuiescingLegacyWrites()
        try HistorySyncAccountBindingStore(bindingURL: binding, replicaURL: replica).initialize(accountIdentifier: "A")
        let provider = ActivationAccount("A"), backend = ActivationBackend("A")
        let operation = activation(root, provider: provider, backend: backend)
        let session = try await operation.activateAfterQuiescingLegacyWrites()
        XCTAssertEqual(try session.store.load(), [record])
        let intent = marker.appendingPathExtension("account-intent")
        XCTAssertFalse(FileManager.default.fileExists(atPath: intent.path))
        let replicaBytes = try Data(contentsOf: replica), bindingBytes = try Data(contentsOf: binding)
        try FileManager.default.removeItem(at: marker)
        do { _ = try await operation.activateAfterQuiescingLegacyWrites(); XCTFail("expected missing activated state") }
        catch HistorySyncAccountActivation.Failure.missingActivatedState { }
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: intent.path))
        XCTAssertEqual(try Data(contentsOf: replica), replicaBytes)
        XCTAssertEqual(try Data(contentsOf: binding), bindingBytes)
    }

    func testConcurrentDifferentAccountsCannotBothActivate() async throws {
        let root = root(), legacy = root.appendingPathComponent("legacy.json")
        let record = entry()
        try CalculationHistoryStore(fileURL: legacy).append(record)
        let providerA = ActivationAccount("A"), providerB = ActivationAccount("B")
        let backendA = ActivationBackend("A"), backendB = ActivationBackend("B")
        let first = activation(root, provider: providerA, backend: backendA)
        let second = activation(root, provider: providerB, backend: backendB)
        let winners = await withTaskGroup(of: String?.self) { group in
            group.addTask { do { _ = try await first.activateAfterQuiescingLegacyWrites(); return "A" } catch { return nil } }
            group.addTask { do { _ = try await second.activateAfterQuiescingLegacyWrites(); return "B" } catch { return nil } }
            var result: [String] = []
            for await value in group { if let value { result.append(value) } }
            return result
        }
        XCTAssertEqual(winners.count, 1)
        let winner = try XCTUnwrap(winners.first)
        let binding = try HistorySyncAccountBindingStore(bindingURL: root.appendingPathComponent("binding.json"), replicaURL: root.appendingPathComponent("replica.json"))
        try binding.verify(accountIdentifier: winner)
        XCTAssertThrowsError(try binding.verify(accountIdentifier: winner == "A" ? "B" : "A"))
        let session = try await (winner == "A" ? first : second).activateAfterQuiescingLegacyWrites()
        XCTAssertEqual(try session.store.load(), [record])
        let aCount = await backendA.count(), bCount = await backendB.count()
        XCTAssertEqual(aCount, 0)
        XCTAssertEqual(bCount, 0)
    }

    func testOverlappingPathsAreRejectedBeforeMigration() async throws {
        let root = root(), legacy = root.appendingPathComponent("legacy.json")
        try CalculationHistoryStore(fileURL: legacy).append(entry())
        let original = try Data(contentsOf: legacy)
        let account = ActivationAccount("A"), backend = ActivationBackend("A")
        do { _ = try await activation(root, provider: account, backend: backend, binding: legacy).activateAfterQuiescingLegacyWrites(); XCTFail("expected path overlap") }
        catch HistorySyncAccountActivation.Failure.overlappingPaths { }
        XCTAssertEqual(try Data(contentsOf: legacy), original)
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("marker.json").path))
    }
}
