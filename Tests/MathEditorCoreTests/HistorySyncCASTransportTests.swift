import Foundation
import XCTest
@testable import MathEditorCore

private actor DuplicateSnapshotBackend: HistorySyncCASBackend {
    private let records: [HistorySyncRecord]
    private var writes = 0
    init(records: [HistorySyncRecord]) { self.records = records }
    func read() async throws -> HistorySyncCASSnapshot { HistorySyncCASSnapshot(revision: "1", records: records) }
    func compareAndSwap(expectedRevision: String?, records: [HistorySyncRecord]) async throws -> Bool {
        writes += 1
        return true
    }
    func writeCount() -> Int { writes }
}

private actor SimulatedCASBackend: HistorySyncCASBackend {
    enum Failure: Error { case uncertainCommit }
    private var revision: Int?
    private var records: [HistorySyncRecord] = []
    private var injected: HistorySyncRecord?
    private var conflictsRemaining = 0
    private var failAfterCommit = false
    private var malformed = false
    private var writes = 0

    func injectOnConflict(_ record: HistorySyncRecord) { injected = record }
    func forceConflicts(_ count: Int) { conflictsRemaining = count }
    func failNextAfterCommit() { failAfterCommit = true }
    func setMalformed() { malformed = true }
    func writeCount() -> Int { writes }
    func stored() -> [HistorySyncRecord] { records }

    func read() async throws -> HistorySyncCASSnapshot {
        if malformed { return HistorySyncCASSnapshot(revision: nil, records: records) }
        return HistorySyncCASSnapshot(revision: revision.map(String.init), records: records)
    }

    func compareAndSwap(expectedRevision: String?, records newRecords: [HistorySyncRecord]) async throws -> Bool {
        if let injected {
            self.injected = nil
            records = try HistorySyncMerge.merge(records, [injected])
            revision = (revision ?? 0) + 1
            return false
        }
        if conflictsRemaining > 0 {
            conflictsRemaining -= 1
            revision = (revision ?? 0) + 1
            return false
        }
        guard revision.map(String.init) == expectedRevision else { return false }
        records = newRecords
        revision = (revision ?? 0) + 1
        writes += 1
        if failAfterCommit { failAfterCommit = false; throw Failure.uncertainCommit }
        return true
    }
}

final class HistorySyncCASTransportTests: XCTestCase {
    func testDuplicateRemoteIdentifiersAreRejectedWithoutWriting() async throws {
        let first = record(1, device: deviceA)
        let newer = record(1, device: deviceB, counter: 2, deleted: true)
        for records in [[first, first], [first, newer]] {
            for incoming in [[], [record(2, device: deviceA)]] {
                let backend = DuplicateSnapshotBackend(records: records)
                let transport = try HistorySyncCASTransport(backend: backend)
                do {
                    _ = try await transport.exchange(incoming)
                    XCTFail("expected duplicate remote identifier rejection")
                } catch HistorySyncCASTransport.Failure.invalidRemoteSnapshot { }
                let writes = await backend.writeCount()
                XCTAssertEqual(writes, 0)
            }
        }
    }

    private let deviceA = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    private let deviceB = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
    private func record(_ suffix: Int, device: UUID, counter: UInt64 = 1, deleted: Bool = false) -> HistorySyncRecord {
        let id = UUID(uuidString: String(format: "10000000-0000-0000-0000-%012d", suffix))!
        let entry = CalculationHistoryEntry(id: id, createdAt: Date(timeIntervalSince1970: 10), snapshot: EditorSnapshot(expression: [.number("1")], cursor: Cursor()), formulaText: String(suffix), result: String(suffix), angleUnit: "DEG", displayPrecision: 10)
        return HistorySyncRecord(id: id, version: HistorySyncVersion(counter: counter, deviceID: device), entry: deleted ? nil : entry)
    }

    func testCoordinatorsConvergeThroughConditionalBackend() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let backend = SimulatedCASBackend()
        let transport = try HistorySyncCASTransport(backend: backend)
        let first = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("a"), deviceID: deviceA)
        let second = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("b"), deviceID: deviceB)
        try first.merge([record(1, device: deviceA)])
        try second.merge([record(2, device: deviceB)])
        let syncA = HistorySyncCoordinator(store: first, transport: transport)
        let syncB = HistorySyncCoordinator(store: second, transport: transport)
        _ = try await syncA.synchronize()
        _ = try await syncB.synchronize()
        _ = try await syncA.synchronize()
        XCTAssertEqual(try first.snapshot(), try second.snapshot())
        XCTAssertEqual(try first.load().count, 2)
    }

    func testConflictReloadsAndPreservesBothRecordsAndDeletes() async throws {
        let backend = SimulatedCASBackend()
        let transport = try HistorySyncCASTransport(backend: backend)
        let first = record(1, device: deviceA), other = record(2, device: deviceB)
        await backend.injectOnConflict(other)
        let merged = try await transport.exchange([first])
        XCTAssertEqual(merged.count, 2)
        let stored = await backend.stored()
        XCTAssertEqual(stored, merged)
        let deletion = record(1, device: deviceB, counter: 2, deleted: true)
        let afterDelete = try await transport.exchange([deletion])
        XCTAssertNil(afterDelete.first(where: { $0.id == first.id })?.entry)
        let retry = try await transport.exchange([first])
        XCTAssertNil(retry.first(where: { $0.id == first.id })?.entry)
    }

    func testUncertainCommitCanBeRetriedWithoutDuplicate() async throws {
        let backend = SimulatedCASBackend()
        let transport = try HistorySyncCASTransport(backend: backend)
        let first = record(1, device: deviceA)
        await backend.failNextAfterCommit()
        do { _ = try await transport.exchange([first]); XCTFail("expected uncertain result") } catch SimulatedCASBackend.Failure.uncertainCommit { }
        let retried = try await transport.exchange([first])
        XCTAssertEqual(retried, [first])
        let count = await backend.writeCount()
        XCTAssertEqual(count, 1)
    }

    func testConflictLimitAndInvalidRemoteAreRejected() async throws {
        let backend = SimulatedCASBackend()
        let transport = try HistorySyncCASTransport(backend: backend, maxAttempts: 2)
        let first = record(1, device: deviceA)
        await backend.forceConflicts(2)
        do { _ = try await transport.exchange([first]); XCTFail("expected conflict limit") } catch HistorySyncCASTransport.Failure.conflictLimit { }
        let after = await backend.stored()
        XCTAssertTrue(after.isEmpty)
        _ = try await transport.exchange([first])
        await backend.setMalformed()
        do { _ = try await transport.exchange([first]); XCTFail("expected malformed snapshot") } catch HistorySyncCASTransport.Failure.invalidRemoteSnapshot { }
    }

    func testCapacityLimitPreventsWrite() async throws {
        let backend = SimulatedCASBackend()
        let transport = try HistorySyncCASTransport(backend: backend, maxRecords: 1)
        do { _ = try await transport.exchange([record(1, device: deviceA), record(2, device: deviceB)]); XCTFail("expected capacity error") }
        catch HistorySyncCASTransport.Failure.capacityExceeded { }
        let writes = await backend.writeCount()
        XCTAssertEqual(writes, 0)
        let tiny = try HistorySyncCASTransport(backend: backend, maxJSONBytes: 1)
        do { _ = try await tiny.exchange([record(1, device: deviceA)]); XCTFail("expected byte limit") }
        catch HistorySyncCASTransport.Failure.capacityExceeded { }
        XCTAssertThrowsError(try HistorySyncCASTransport(backend: backend, maxAttempts: 0))
    }
}
