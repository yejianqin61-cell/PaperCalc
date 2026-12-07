import Foundation
import XCTest
@testable import MathEditorCore

private actor TestAccountProvider: HistorySyncAccountProvider {
    private var account: String?
    private var sequence: [String?] = []
    init(_ account: String?) { self.account = account }
    func set(_ value: String?) { account = value; sequence = [] }
    func useSequence(_ values: [String?]) { sequence = values }
    func currentAccountIdentifier() async throws -> String? {
        if !sequence.isEmpty { account = sequence.removeFirst() }
        return account
    }
}

private actor TestAccountBackend: HistorySyncAccountBoundCASBackend {
    nonisolated let boundAccountIdentifier: String
    private var revision: Int?
    private var records: [HistorySyncRecord] = []
    private var reads = 0
    private var writes = 0
    init(account: String) { boundAccountIdentifier = account }
    func read() async throws -> HistorySyncCASSnapshot {
        reads += 1
        return HistorySyncCASSnapshot(revision: revision.map(String.init), records: records)
    }
    func compareAndSwap(expectedRevision: String?, records: [HistorySyncRecord]) async throws -> Bool {
        writes += 1
        guard revision.map(String.init) == expectedRevision else { return false }
        self.records = records
        revision = (revision ?? 0) + 1
        return true
    }
    func counts() -> (Int, Int) { (reads, writes) }
}

final class HistorySyncAccountScopedBackendTests: XCTestCase {
    private func binding(replicaURL: URL? = nil) throws -> HistorySyncAccountBindingStore {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        let result = try HistorySyncAccountBindingStore(bindingURL: directory.appendingPathComponent("binding.json"), replicaURL: replicaURL ?? directory.appendingPathComponent("replica.json"))
        try result.initialize(accountIdentifier: "A")
        return result
    }
    private func entry() -> CalculationHistoryEntry {
        CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number("7")], cursor: Cursor()), formulaText: "7", result: "7", angleUnit: "DEG", displayPrecision: 10)
    }
    func testUnavailableAndChangedAccountsDoNotTouchBackend() async throws {
        let provider = TestAccountProvider(nil), backend = TestAccountBackend(account: "A")
        let scoped = try HistorySyncAccountScopedBackend(provider: provider, backend: backend, binding: try binding())
        do { _ = try await scoped.read(); XCTFail("expected unavailable account") }
        catch HistorySyncAccountScopedBackend.Failure.accountUnavailable { }
        await provider.set("B")
        do { _ = try await scoped.compareAndSwap(expectedRevision: nil, records: []); XCTFail("expected account change") }
        catch HistorySyncAccountScopedBackend.Failure.accountChanged { }
        let counts = await backend.counts()
        XCTAssertEqual(counts.0, 0)
        XCTAssertEqual(counts.1, 0)
        XCTAssertThrowsError(try HistorySyncAccountScopedBackend(provider: provider, backend: TestAccountBackend(account: ""), binding: try binding()))
        XCTAssertThrowsError(try HistorySyncAccountScopedBackend(provider: provider, backend: TestAccountBackend(account: String(repeating: "a", count: 257)), binding: try binding()))
    }
    func testCancellationDoesNotReachBackend() async throws {
        let provider = TestAccountProvider("A"), backend = TestAccountBackend(account: "A")
        let scoped = try HistorySyncAccountScopedBackend(provider: provider, backend: backend, binding: try binding())
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await scoped.read()
        }
        do { _ = try await task.value; XCTFail("expected cancellation") }
        catch is CancellationError { }
        let counts = await backend.counts()
        XCTAssertEqual(counts.0, 0)
    }
    func testAccountChangeAfterReadDiscardsSnapshot() async throws {
        let provider = TestAccountProvider("A"), backend = TestAccountBackend(account: "A")
        let scoped = try HistorySyncAccountScopedBackend(provider: provider, backend: backend, binding: try binding())
        await provider.useSequence(["A", "B"])
        do { _ = try await scoped.read(); XCTFail("expected account change") }
        catch HistorySyncAccountScopedBackend.Failure.accountChanged { }
        let counts = await backend.counts()
        XCTAssertEqual(counts.0, 1)
        XCTAssertEqual(counts.1, 0)
    }
    func testAccountChangeAfterWriteIsReportedAsUncertain() async throws {
        let provider = TestAccountProvider("A"), backend = TestAccountBackend(account: "A")
        let scoped = try HistorySyncAccountScopedBackend(provider: provider, backend: backend, binding: try binding())
        await provider.useSequence(["A", nil])
        do { _ = try await scoped.compareAndSwap(expectedRevision: nil, records: []); XCTFail("expected unavailable account") }
        catch HistorySyncAccountScopedBackend.Failure.accountUnavailable { }
        let counts = await backend.counts()
        XCTAssertEqual(counts.1, 1)
        let snapshot = try await backend.read()
        XCTAssertEqual(snapshot.revision, "1")
        await provider.set("A")
        let retried = try await scoped.compareAndSwap(expectedRevision: nil, records: [])
        XCTAssertFalse(retried)
    }
    func testDifferentAccountOrMissingBindingCannotSendExistingReplica() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let replicaURL = directory.appendingPathComponent("replica.json")
        let bindingURL = directory.appendingPathComponent("binding.json")
        let store = HistorySyncReplicaStore(fileURL: replicaURL, deviceID: UUID())
        try store.append(entry())
        let before = try store.snapshot()
        let binding = try HistorySyncAccountBindingStore(bindingURL: bindingURL, replicaURL: replicaURL)
        try binding.initialize(accountIdentifier: "A")
        let provider = TestAccountProvider("B"), otherBackend = TestAccountBackend(account: "B")
        let scoped = try HistorySyncAccountScopedBackend(provider: provider, backend: otherBackend, binding: binding)
        let coordinator = HistorySyncCoordinator(store: store, transport: try HistorySyncCASTransport(backend: scoped))
        do { _ = try await coordinator.synchronize(); XCTFail("expected account binding mismatch") }
        catch HistorySyncAccountBindingStore.Failure.accountMismatch { }
        let otherCounts = await otherBackend.counts()
        XCTAssertEqual(otherCounts.0, 0)
        XCTAssertEqual(otherCounts.1, 0)
        XCTAssertEqual(try store.snapshot(), before)
        try FileManager.default.removeItem(at: bindingURL)
        let originalBackend = TestAccountBackend(account: "A")
        await provider.set("A")
        let originalScoped = try HistorySyncAccountScopedBackend(provider: provider, backend: originalBackend, binding: binding)
        let originalCoordinator = HistorySyncCoordinator(store: store, transport: try HistorySyncCASTransport(backend: originalScoped))
        do { _ = try await originalCoordinator.synchronize(); XCTFail("expected missing binding") }
        catch HistorySyncAccountBindingStore.Failure.notInitialized { }
        let originalCounts = await originalBackend.counts()
        XCTAssertEqual(originalCounts.0, 0)
        XCTAssertEqual(originalCounts.1, 0)
        XCTAssertEqual(try store.snapshot(), before)
        XCTAssertFalse(FileManager.default.fileExists(atPath: bindingURL.path))
    }

    func testCoordinatorKeepsLocalHistoryWhileAccountUnavailable() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = HistorySyncReplicaStore(fileURL: directory.appendingPathComponent("replica.json"), deviceID: UUID())
        try store.append(entry())
        let before = try store.snapshot()
        let provider = TestAccountProvider(nil), backend = TestAccountBackend(account: "A")
        let scoped = try HistorySyncAccountScopedBackend(provider: provider, backend: backend, binding: try binding(replicaURL: directory.appendingPathComponent("replica.json")))
        let transport = try HistorySyncCASTransport(backend: scoped)
        let coordinator = HistorySyncCoordinator(store: store, transport: transport)
        do { _ = try await coordinator.synchronize(); XCTFail("expected unavailable account") }
        catch HistorySyncAccountScopedBackend.Failure.accountUnavailable { }
        XCTAssertEqual(try store.snapshot(), before)
        await provider.set("A")
        let result = try await coordinator.synchronize()
        XCTAssertFalse(result.needsAnotherSync)
        let remote = try await backend.read()
        XCTAssertEqual(remote.records, before)
    }
}
