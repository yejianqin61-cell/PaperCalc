import Foundation
import XCTest
@testable import MathEditorCore

private actor RetryTransport: HistorySyncTransport {
    enum Failure: Error { case transient, permanent }
    private(set) var calls = 0
    private var remote: [HistorySyncRecord] = []
    private let failures: [Failure]
    private let mutate: (@Sendable (Int) throws -> Void)?
    init(failures: [Failure] = [], mutate: (@Sendable (Int) throws -> Void)? = nil) {
        self.failures = failures
        self.mutate = mutate
    }
    func exchange(_ records: [HistorySyncRecord]) async throws -> [HistorySyncRecord] {
        calls += 1
        remote = try HistorySyncMerge.merge(remote, records)
        try mutate?(calls)
        if calls <= failures.count { throw failures[calls - 1] }
        return remote
    }
    func snapshot() -> [HistorySyncRecord] { remote }
}

final class HistorySyncRetryRunnerTests: XCTestCase {
    private func root() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }
    private func entry(_ id: UUID, _ value: String) -> CalculationHistoryEntry {
        CalculationHistoryEntry(id: id, createdAt: Date(timeIntervalSince1970: 1), snapshot: EditorSnapshot(expression: [.number(value)], cursor: Cursor()), formulaText: value, result: value, angleUnit: "DEG", displayPrecision: 10)
    }
    private func runner(_ store: HistorySyncReplicaStore, _ transport: RetryTransport, attempts: Int = 3, delay: Duration = .zero) throws -> HistorySyncRetryRunner {
        try HistorySyncRetryRunner(coordinator: HistorySyncCoordinator(store: store, transport: transport), maxAttempts: attempts, retryDelay: delay) { error in
            (error as? RetryTransport.Failure) == .transient
        }
    }

    func testRetryAfterUncertainCommitIsIdempotent() async throws {
        let directory = try root()
        let store = HistorySyncReplicaStore(fileURL: directory.appendingPathComponent("replica"), deviceID: UUID())
        try store.append(entry(UUID(), "1"))
        let transport = RetryTransport(failures: [.transient])
        let result = try await runner(store, transport).synchronize()
        XCTAssertEqual(result.attempts, 2)
        XCTAssertFalse(result.needsAnotherSync)
        let remote = await transport.snapshot()
        XCTAssertEqual(remote, try store.snapshot())
        XCTAssertEqual(remote.count, 1)
    }

    func testTransientFailureStopsAtLimitWithoutLosingData() async throws {
        let directory = try root()
        let store = HistorySyncReplicaStore(fileURL: directory.appendingPathComponent("replica"), deviceID: UUID())
        try store.append(entry(UUID(), "4"))
        let before = try store.snapshot()
        let transport = RetryTransport(failures: [.transient, .transient, .transient])
        do { _ = try await runner(store, transport).synchronize(); XCTFail("expected exhausted retries") }
        catch RetryTransport.Failure.transient { }
        let calls = await transport.calls
        XCTAssertEqual(calls, 3)
        XCTAssertEqual(try store.snapshot(), before)
        let remote = await transport.snapshot()
        XCTAssertEqual(remote, before)
    }

    func testPermanentFailureStopsAndLeavesLocalData() async throws {
        let directory = try root()
        let store = HistorySyncReplicaStore(fileURL: directory.appendingPathComponent("replica"), deviceID: UUID())
        try store.append(entry(UUID(), "2"))
        let before = try store.snapshot()
        let transport = RetryTransport(failures: [.permanent])
        do { _ = try await runner(store, transport).synchronize(); XCTFail("expected permanent failure") }
        catch RetryTransport.Failure.permanent { }
        let calls = await transport.calls
        XCTAssertEqual(calls, 1)
        XCTAssertEqual(try store.snapshot(), before)
    }

    func testLocalChangeDuringExchangeIsResentAndBounded() async throws {
        let directory = try root()
        let store = HistorySyncReplicaStore(fileURL: directory.appendingPathComponent("replica"), deviceID: UUID())
        try store.append(entry(UUID(), "1"))
        let second = entry(UUID(), "2")
        let transport = RetryTransport(mutate: { call in if call == 1 { try store.append(second) } })
        let result = try await runner(store, transport).synchronize()
        XCTAssertEqual(result.attempts, 2)
        XCTAssertFalse(result.needsAnotherSync)
        let remote = await transport.snapshot()
        XCTAssertEqual(remote, try store.snapshot())
        XCTAssertEqual(remote.count, 2)

        let another = entry(UUID(), "3")
        let limited = RetryTransport(mutate: { call in if call == 1 { try store.append(another) } })
        let pending = try await runner(store, limited, attempts: 1).synchronize()
        XCTAssertEqual(pending.attempts, 1)
        XCTAssertTrue(pending.needsAnotherSync)
        XCTAssertEqual(try store.load().count, 3)
    }

    func testCancellationStopsRetryDelay() async throws {
        let directory = try root()
        let store = HistorySyncReplicaStore(fileURL: directory.appendingPathComponent("replica"), deviceID: UUID())
        let transport = RetryTransport(failures: [.transient])
        let retryRunner = try runner(store, transport, delay: .seconds(60))
        let task = Task { try await retryRunner.synchronize() }
        for _ in 0..<400 {
            if await transport.calls > 0 { break }
            try await Task.sleep(for: .milliseconds(5))
        }
        task.cancel()
        do { _ = try await task.value; XCTFail("expected cancellation") } catch is CancellationError { }
        let calls = await transport.calls
        XCTAssertEqual(calls, 1)
    }

    func testInvalidConfigurationIsRejected() throws {
        let store = HistorySyncReplicaStore(fileURL: try root().appendingPathComponent("replica"), deviceID: UUID())
        let coordinator = HistorySyncCoordinator(store: store, transport: RetryTransport())
        for attempts in [0, 17] {
            XCTAssertThrowsError(try HistorySyncRetryRunner(coordinator: coordinator, maxAttempts: attempts, isRetryable: { _ in true }))
        }
        XCTAssertThrowsError(try HistorySyncRetryRunner(coordinator: coordinator, retryDelay: .seconds(-1), isRetryable: { _ in true }))
        XCTAssertThrowsError(try HistorySyncRetryRunner(coordinator: coordinator, retryDelay: .seconds(61), isRetryable: { _ in true }))
    }
}
