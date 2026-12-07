import Foundation
import XCTest
@testable import MathEditorCore

final class HistorySyncReplicaStoreTests: XCTestCase {
    private let deviceA = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    private let deviceB = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
    private let id = UUID(uuidString: "10000000-0000-0000-0000-000000000001")!

    private func entry(_ result: String) -> CalculationHistoryEntry {
        CalculationHistoryEntry(id: id, createdAt: Date(timeIntervalSince1970: 10), snapshot: EditorSnapshot(expression: [.number("1")], cursor: Cursor()), formulaText: "1", result: result, angleUnit: "DEG", displayPrecision: 10)
    }
    private func temporaryDirectory() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }
        return root
    }

    func testOfflineReplicasConvergeAndRetainDeletesAfterRestart() throws {
        let root = try temporaryDirectory()
        let urlA = root.appendingPathComponent("a.json"), urlB = root.appendingPathComponent("b.json")
        let a = HistorySyncReplicaStore(fileURL: urlA, deviceID: deviceA)
        let b = HistorySyncReplicaStore(fileURL: urlB, deviceID: deviceB)
        try a.upsert(entry("1"))
        try a.upsert(entry("1"))
        XCTAssertEqual(try a.snapshot().first?.version.counter, 1)
        try b.merge(a.snapshot())
        try a.upsert(entry("2"))
        try b.upsert(entry("3"))
        let offlineA = try a.snapshot(), offlineB = try b.snapshot()
        try a.merge(offlineB)
        try b.merge(offlineA)
        XCTAssertEqual(try a.snapshot(), try b.snapshot())
        XCTAssertEqual(try a.snapshot().first?.entry?.result, "3")
        try a.delete(id: id)
        try a.delete(id: id)
        let reopened = HistorySyncReplicaStore(fileURL: urlA, deviceID: deviceA)
        XCTAssertNil(try reopened.snapshot().first?.entry)
        XCTAssertEqual(try reopened.snapshot().first?.version.counter, 3)
        try b.merge(reopened.snapshot())
        try b.merge(offlineA)
        XCTAssertNil(try b.snapshot().first?.entry)
        try b.upsert(entry("4"))
        XCTAssertEqual(try b.snapshot().first?.version.counter, 4)
        try reopened.merge(b.snapshot())
        XCTAssertEqual(try reopened.snapshot(), try b.snapshot())
    }

    func testInvalidMergeAndDeviceMismatchPreserveData() throws {
        let root = try temporaryDirectory(), url = root.appendingPathComponent("history.json")
        let store = HistorySyncReplicaStore(fileURL: url, deviceID: deviceA)
        try store.upsert(entry("1"))
        let before = try Data(contentsOf: url)
        let invalid = HistorySyncRecord(id: id, version: HistorySyncVersion(counter: 0, deviceID: deviceB), entry: entry("invalid"))
        XCTAssertThrowsError(try store.merge([invalid]))
        XCTAssertEqual(try Data(contentsOf: url), before)
        let wrongDevice = HistorySyncReplicaStore(fileURL: url, deviceID: deviceB)
        XCTAssertThrowsError(try wrongDevice.upsert(entry("2"))) {
            XCTAssertEqual($0 as? HistorySyncReplicaStore.Failure, .deviceMismatch)
        }
        XCTAssertEqual(try Data(contentsOf: url), before)
    }

    func testCounterOverflowAndUnsupportedVersionFailClosed() throws {
        let root = try temporaryDirectory(), url = root.appendingPathComponent("history.json")
        let store = HistorySyncReplicaStore(fileURL: url, deviceID: deviceA)
        let max = HistorySyncRecord(id: id, version: HistorySyncVersion(counter: .max, deviceID: deviceB), entry: entry("max"))
        try store.merge([max])
        let before = try Data(contentsOf: url)
        XCTAssertThrowsError(try store.delete(id: id)) {
            XCTAssertEqual($0 as? HistorySyncReplicaStore.Failure, .counterOverflow)
        }
        XCTAssertEqual(try Data(contentsOf: url), before)
        let unsupported = Data("{\"version\":99}".utf8)
        try unsupported.write(to: url)
        XCTAssertThrowsError(try store.upsert(entry("1"))) {
            XCTAssertEqual($0 as? HistorySyncReplicaStore.Failure, .unsupportedVersion(99))
        }
        XCTAssertEqual(try Data(contentsOf: url), unsupported)
    }
}
