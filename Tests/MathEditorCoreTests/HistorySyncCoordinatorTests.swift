import Foundation
import XCTest
@testable import MathEditorCore

private actor DuplicateResponseTransport: HistorySyncTransport {
    private var response: [HistorySyncRecord]
    init(response: [HistorySyncRecord]) { self.response = response }
    func setResponse(_ response: [HistorySyncRecord]) { self.response = response }
    func exchange(_ records: [HistorySyncRecord]) async throws -> [HistorySyncRecord] { response }
}

private actor SimulatedHistoryTransport: HistorySyncTransport {
    enum Failure: Error { case uncertainCommit }
    private var records: [HistorySyncRecord] = []
    private var failAfterCommit = false
    private var omitAcknowledgement = false
    private var suspend = false
    private var started = false
    private var startedWaiter: CheckedContinuation<Void, Never>?
    private var releaseWaiter: CheckedContinuation<Void, Never>?

    func setFailAfterCommit() { failAfterCommit = true }
    func setOmitAcknowledgement() { omitAcknowledgement = true }
    func suspendNextExchange() { suspend = true; started = false }
    func waitUntilStarted() async {
        if started { return }
        await withCheckedContinuation { startedWaiter = $0 }
    }
    func release() { releaseWaiter?.resume(); releaseWaiter = nil }
    func snapshot() -> [HistorySyncRecord] { records }

    func exchange(_ incoming: [HistorySyncRecord]) async throws -> [HistorySyncRecord] {
        if suspend {
            suspend = false
            started = true
            startedWaiter?.resume(); startedWaiter = nil
            await withCheckedContinuation { releaseWaiter = $0 }
        }
        // Simulate a server that can finish committing after the client cancels.
        let previous = records
        records = try await Task.detached { try HistorySyncMerge.merge(previous, incoming) }.value
        if failAfterCommit { failAfterCommit = false; throw Failure.uncertainCommit }
        if omitAcknowledgement { omitAcknowledgement = false; return [] }
        return records
    }
}

final class HistorySyncCoordinatorTests: XCTestCase {
    private let a = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    private let b = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
    private let id = UUID(uuidString: "10000000-0000-0000-0000-000000000001")!

    private func entry(_ value: String) -> CalculationHistoryEntry {
        CalculationHistoryEntry(id: id, createdAt: Date(timeIntervalSince1970: 10), snapshot: EditorSnapshot(expression: [.number("1")], cursor: Cursor()), formulaText: "1", result: value, angleUnit: "DEG", displayPrecision: 10)
    }
    private func temporaryDirectory() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }
        return root
    }

    func testDuplicateTransportResponseLeavesLocalStateUnchangedAndCanRetry() async throws {
        let root = try temporaryDirectory()
        let store = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("a"), deviceID: a)
        try store.upsert(entry("1"))
        let before = try store.snapshot()
        let saved = try XCTUnwrap(before.first)
        let newerDeletion = HistorySyncRecord(id: saved.id, version: HistorySyncVersion(counter: 2, deviceID: b), entry: nil)
        let transport = DuplicateResponseTransport(response: [])
        let coordinator = HistorySyncCoordinator(store: store, transport: transport)
        for response in [[saved, saved], [saved, newerDeletion]] {
            await transport.setResponse(response)
            do { _ = try await coordinator.synchronize(); XCTFail("expected duplicate rejection") }
            catch HistorySyncCoordinator.Failure.duplicateRemoteIdentifier { }
            XCTAssertEqual(try store.snapshot(), before)
        }
        await transport.setResponse(before)
        let result = try await coordinator.synchronize()
        XCTAssertFalse(result.needsAnotherSync)
        XCTAssertEqual(try store.snapshot(), before)
    }

    func testTwoReplicasAndDeletionConverge() async throws {
        let root = try temporaryDirectory()
        let first = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("a"), deviceID: a)
        let second = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("b"), deviceID: b)
        let remote = SimulatedHistoryTransport()
        let coordinatorA = HistorySyncCoordinator(store: first, transport: remote)
        let coordinatorB = HistorySyncCoordinator(store: second, transport: remote)
        try first.upsert(entry("1"))
        let sent = try await coordinatorA.synchronize()
        XCTAssertFalse(sent.needsAnotherSync)
        _ = try await coordinatorB.synchronize()
        XCTAssertEqual(try first.snapshot(), try second.snapshot())
        try second.delete(id: id)
        _ = try await coordinatorB.synchronize()
        _ = try await coordinatorA.synchronize()
        XCTAssertNil(try first.snapshot().first?.entry)
        XCTAssertEqual(try first.snapshot(), try second.snapshot())
    }

    func testRetryAfterUncertainCommitAndRejectIncompleteReply() async throws {
        let root = try temporaryDirectory()
        let store = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("a"), deviceID: a)
        let remote = SimulatedHistoryTransport()
        let coordinator = HistorySyncCoordinator(store: store, transport: remote)
        try store.upsert(entry("1"))
        await remote.setFailAfterCommit()
        do { _ = try await coordinator.synchronize(); XCTFail("expected uncertain result") } catch SimulatedHistoryTransport.Failure.uncertainCommit { }
        let remoteAfterFailure = await remote.snapshot()
        XCTAssertEqual(remoteAfterFailure, try store.snapshot())
        let retried = try await coordinator.synchronize()
        XCTAssertFalse(retried.needsAnotherSync)
        try store.upsert(entry("2"))
        let before = try store.snapshot()
        await remote.setOmitAcknowledgement()
        do { _ = try await coordinator.synchronize(); XCTFail("expected incomplete acknowledgement") }
        catch HistorySyncCoordinator.Failure.incompleteAcknowledgement { }
        XCTAssertEqual(try store.snapshot(), before)
        let recovered = try await coordinator.synchronize()
        XCTAssertFalse(recovered.needsAnotherSync)
    }

    func testConcurrentSyncRejectedAndLocalEditRetained() async throws {
        let root = try temporaryDirectory()
        let store = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("a"), deviceID: a)
        let remote = SimulatedHistoryTransport()
        let coordinator = HistorySyncCoordinator(store: store, transport: remote)
        try store.upsert(entry("1"))
        await remote.suspendNextExchange()
        let running = Task { try await coordinator.synchronize() }
        await remote.waitUntilStarted()
        do { _ = try await coordinator.synchronize(); XCTFail("expected concurrent rejection") }
        catch HistorySyncCoordinator.Failure.alreadySyncing { }
        try store.upsert(entry("2"))
        await remote.release()
        let result = try await running.value
        XCTAssertTrue(result.needsAnotherSync)
        XCTAssertEqual(try store.snapshot().first?.entry?.result, "2")
        let next = try await coordinator.synchronize()
        XCTAssertFalse(next.needsAnotherSync)
        let remoteAfter = await remote.snapshot()
        XCTAssertEqual(remoteAfter, try store.snapshot())
    }

    func testDeletionDuringExchangeIsNotResurrectedAndConverges() async throws {
        let root = try temporaryDirectory()
        let first = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("a"), deviceID: a)
        let second = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("b"), deviceID: b)
        let remote = SimulatedHistoryTransport()
        let coordinatorA = HistorySyncCoordinator(store: first, transport: remote)
        let coordinatorB = HistorySyncCoordinator(store: second, transport: remote)
        try first.upsert(entry("1"))
        await remote.suspendNextExchange()
        let running = Task { try await coordinatorA.synchronize() }
        await remote.waitUntilStarted()
        try first.delete(id: id)
        await remote.release()
        let result = try await running.value
        XCTAssertTrue(result.needsAnotherSync)
        XCTAssertTrue(try first.load().isEmpty)
        let tombstone = try XCTUnwrap(first.snapshot().first)
        XCTAssertNil(tombstone.entry)
        XCTAssertEqual(tombstone.version.counter, 2)
        let retried = try await coordinatorA.synchronize()
        XCTAssertFalse(retried.needsAnotherSync)
        _ = try await coordinatorB.synchronize()
        XCTAssertTrue(try second.load().isEmpty)
        XCTAssertEqual(try second.snapshot(), try first.snapshot())
        _ = try await coordinatorB.synchronize()
        let remoteAfter = await remote.snapshot()
        XCTAssertEqual(remoteAfter, try first.snapshot())
    }

    func testCancellationAfterRemoteCommitCanBeRetried() async throws {
        let root = try temporaryDirectory()
        let store = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("a"), deviceID: a)
        let remoteStore = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("b"), deviceID: b)
        let remote = SimulatedHistoryTransport()
        let coordinator = HistorySyncCoordinator(store: store, transport: remote)
        let otherID = UUID(uuidString: "20000000-0000-0000-0000-000000000002")!
        let other = CalculationHistoryEntry(id: otherID, snapshot: EditorSnapshot(expression: [.number("2")], cursor: Cursor()), formulaText: "2", result: "2", angleUnit: "DEG", displayPrecision: 10)
        try remoteStore.upsert(other)
        _ = try await remote.exchange(remoteStore.snapshot())
        try store.upsert(entry("1"))
        await remote.suspendNextExchange()
        let running = Task { try await coordinator.synchronize() }
        await remote.waitUntilStarted()
        running.cancel()
        await remote.release()
        do { _ = try await running.value; XCTFail("expected cancellation") } catch is CancellationError { }
        XCTAssertEqual(try store.snapshot().count, 1)
        let remoteAfter = await remote.snapshot()
        XCTAssertEqual(remoteAfter.count, 2)
        let result = try await coordinator.synchronize()
        XCTAssertFalse(result.needsAnotherSync)
        XCTAssertEqual(try store.snapshot().count, 2)
    }
}
