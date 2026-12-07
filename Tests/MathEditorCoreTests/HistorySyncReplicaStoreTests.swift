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

    func testReplicaReadsRejectFileSymlinkAndPreserveTarget() throws {
        let root = try temporaryDirectory()
        let target = root.appendingPathComponent("replica.json")
        let store = HistorySyncReplicaStore(fileURL: target, deviceID: deviceA)
        try store.append(entry("1"))
        let before = try Data(contentsOf: target)
        let alias = root.appendingPathComponent("alias.json")
        try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: target)
        let aliased = HistorySyncReplicaStore(fileURL: alias, deviceID: deviceA)
        XCTAssertThrowsError(try aliased.snapshot()) { XCTAssertEqual($0 as? HistorySyncFileLock.Failure, .symbolicLink) }
        XCTAssertThrowsError(try aliased.load()) { XCTAssertEqual($0 as? HistorySyncFileLock.Failure, .symbolicLink) }
        XCTAssertThrowsError(try aliased.search("1")) { XCTAssertEqual($0 as? HistorySyncFileLock.Failure, .symbolicLink) }
        XCTAssertThrowsError(try aliased.upsert(entry("2"))) { XCTAssertEqual($0 as? HistorySyncFileLock.Failure, .symbolicLink) }
        let dangling = root.appendingPathComponent("dangling.json")
        let missing = root.appendingPathComponent("missing.json")
        try FileManager.default.createSymbolicLink(at: dangling, withDestinationURL: missing)
        XCTAssertThrowsError(try HistorySyncReplicaStore(fileURL: dangling, deviceID: deviceA).snapshot()) {
            XCTAssertEqual($0 as? HistorySyncFileLock.Failure, .symbolicLink)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: missing.path))
        XCTAssertEqual(try Data(contentsOf: target), before)
        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: alias.path), target.path)
        let directoryAlias = root.appendingPathComponent("directory-alias")
        try FileManager.default.createSymbolicLink(at: directoryAlias, withDestinationURL: root)
        let viaDirectory = HistorySyncReplicaStore(fileURL: directoryAlias.appendingPathComponent("replica.json"), deviceID: deviceA)
        XCTAssertEqual(try viaDirectory.load(), [entry("1")])
    }

    func testAppendPreservesHistoryIdempotenceAndTombstones() throws {
        let root = try temporaryDirectory()
        let store = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("replica"), deviceID: deviceA)
        let value = entry("1")
        try store.append(value)
        try store.append(value)
        XCTAssertEqual(try store.snapshot().first?.version.counter, 1)
        XCTAssertThrowsError(try store.append(entry("different"))) {
            XCTAssertEqual($0 as? HistorySyncReplicaStore.Failure, .duplicateIdentifier)
        }
        try store.delete(id: id)
        XCTAssertThrowsError(try store.append(value)) {
            XCTAssertEqual($0 as? HistorySyncReplicaStore.Failure, .duplicateIdentifier)
        }
        XCTAssertTrue(try store.load().isEmpty)
        XCTAssertNil(try store.snapshot().first?.entry)
    }

    func testVisibleEntriesAndSearchAfterMergeAndDeletion() throws {
        let root = try temporaryDirectory()
        let first = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("a"), deviceID: deviceA)
        let second = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("b"), deviceID: deviceB)
        let earlierID = UUID(uuidString: "20000000-0000-0000-0000-000000000002")!
        let tieID = UUID(uuidString: "30000000-0000-0000-0000-000000000003")!
        func make(_ id: UUID, _ date: Double, _ formula: String, _ result: String) -> CalculationHistoryEntry {
            CalculationHistoryEntry(id: id, createdAt: Date(timeIntervalSince1970: date), snapshot: EditorSnapshot(expression: [.number("1")], cursor: Cursor()), formulaText: formula, result: result, angleUnit: "DEG", displayPrecision: 10)
        }
        let newest = make(id, 20, "SIN(30)", "1/2")
        let earlier = make(earlierID, 10, "cos(0)", "1")
        let tied = make(tieID, 20, "x²", "ZERO")
        try first.upsert(earlier)
        try first.upsert(tied)
        try second.upsert(newest)
        let firstSnapshot = try first.snapshot(), secondSnapshot = try second.snapshot()
        try first.merge(secondSnapshot)
        try second.merge(firstSnapshot)
        XCTAssertEqual(try first.visibleEntries(), [newest, tied, earlier])
        XCTAssertEqual(try second.visibleEntries(), try first.visibleEntries())
        XCTAssertEqual(try first.search("  sin "), [newest])
        XCTAssertEqual(try first.search("zero"), [tied])
        XCTAssertEqual(try first.search("  "), [newest, tied, earlier])
        try first.delete(id: id)
        let reopened = HistorySyncReplicaStore(fileURL: root.appendingPathComponent("a"), deviceID: deviceA)
        XCTAssertEqual(try reopened.visibleEntries(), [tied, earlier])
        XCTAssertTrue(try reopened.search("sin").isEmpty)
        XCTAssertEqual(try reopened.snapshot().count, 3)
    }

    func testLegacyImportIsRepeatableAndPreservesTombstones() throws {
        let root = try temporaryDirectory()
        let legacyURL = root.appendingPathComponent("legacy.json")
        let replicaURL = root.appendingPathComponent("replica.json")
        let legacy = CalculationHistoryStore(fileURL: legacyURL)
        let replica = HistorySyncReplicaStore(fileURL: replicaURL, deviceID: deviceA)
        let first = entry("1")
        let secondID = UUID(uuidString: "20000000-0000-0000-0000-000000000002")!
        let second = CalculationHistoryEntry(id: secondID, createdAt: Date(timeIntervalSince1970: 11), snapshot: first.snapshot, formulaText: "2", result: "2", angleUnit: "RAD", displayPrecision: 20)
        try legacy.append(first)
        try legacy.append(second)
        let original = try Data(contentsOf: legacyURL)
        let initial = try replica.importLegacy(from: legacy)
        XCTAssertEqual(initial.imported, 2)
        XCTAssertEqual(initial.alreadyPresent, 0)
        XCTAssertEqual(try Data(contentsOf: legacyURL), original)
        let again = try replica.importLegacy(from: legacy)
        XCTAssertEqual(again.imported, 0)
        XCTAssertEqual(again.alreadyPresent, 2)
        try replica.delete(id: id)
        let reopened = HistorySyncReplicaStore(fileURL: replicaURL, deviceID: deviceA)
        let afterDelete = try reopened.importLegacy(from: legacy)
        XCTAssertEqual(afterDelete.tombstonesPreserved, 1)
        XCTAssertEqual(afterDelete.alreadyPresent, 1)
        XCTAssertNil(try reopened.snapshot().first(where: { $0.id == id })?.entry)
        XCTAssertEqual(try Data(contentsOf: legacyURL), original)
        let thirdID = UUID(uuidString: "30000000-0000-0000-0000-000000000003")!
        let third = CalculationHistoryEntry(id: thirdID, snapshot: first.snapshot, formulaText: "3", result: "3", angleUnit: "DEG", displayPrecision: 10)
        try legacy.append(third)
        let incremental = try reopened.importLegacy(from: legacy)
        XCTAssertEqual(incremental.imported, 1)
        XCTAssertEqual(incremental.tombstonesPreserved, 1)
        XCTAssertEqual(try reopened.snapshot().first(where: { $0.id == thirdID })?.entry, third)
    }

    func testLegacyImportConflictsAndInvalidFilesDoNotModifyReplica() throws {
        let root = try temporaryDirectory()
        let legacyURL = root.appendingPathComponent("legacy.json"), replicaURL = root.appendingPathComponent("replica.json")
        let legacy = CalculationHistoryStore(fileURL: legacyURL)
        let replica = HistorySyncReplicaStore(fileURL: replicaURL, deviceID: deviceA)
        try legacy.append(entry("1"))
        let otherID = UUID(uuidString: "20000000-0000-0000-0000-000000000002")!
        let other = CalculationHistoryEntry(id: otherID, snapshot: EditorSnapshot(expression: [.number("2")], cursor: Cursor()), formulaText: "2", result: "2", angleUnit: "DEG", displayPrecision: 10)
        try legacy.append(other)
        try replica.upsert(entry("different"))
        let before = try Data(contentsOf: replicaURL)
        XCTAssertThrowsError(try replica.importLegacy(from: legacy)) {
            XCTAssertEqual($0 as? HistorySyncReplicaStore.Failure, .legacyConflict(self.id))
        }
        XCTAssertEqual(try Data(contentsOf: replicaURL), before)
        let unsupported = Data("{\"version\":99}".utf8)
        try unsupported.write(to: legacyURL)
        XCTAssertThrowsError(try replica.importLegacy(from: legacy))
        XCTAssertEqual(try Data(contentsOf: replicaURL), before)
        XCTAssertEqual(try Data(contentsOf: legacyURL), unsupported)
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
