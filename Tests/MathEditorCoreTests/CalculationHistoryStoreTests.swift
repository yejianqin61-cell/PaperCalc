import Foundation
import XCTest
@testable import MathEditorCore

final class CalculationHistoryStoreTests: XCTestCase {
    func testDeletePreservesOtherEntriesAndInvalidFiles() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("history.json")
        let store = CalculationHistoryStore(fileURL: url)
        let snapshot = EditorSnapshot(expression: [.number("1")], cursor: Cursor())
        let first = CalculationHistoryEntry(snapshot: snapshot, formulaText: "1", result: "1", angleUnit: "DEG", displayPrecision: 10)
        let second = CalculationHistoryEntry(snapshot: snapshot, formulaText: "2", result: "2", angleUnit: "DEG", displayPrecision: 10)
        try store.append(first)
        try store.append(second)
        try store.delete(id: first.id)
        try store.delete(id: first.id)
        XCTAssertEqual(try CalculationHistoryStore(fileURL: url).load(), [second])
        let unsupported = Data("{\"version\":99}".utf8)
        try unsupported.write(to: url)
        XCTAssertThrowsError(try store.delete(id: second.id))
        XCTAssertEqual(try Data(contentsOf: url), unsupported)
    }
    func testDuplicateIdentifiersInArchiveFailWithoutOverwriting() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("history.json")
        let store = CalculationHistoryStore(fileURL: url)
        let snapshot = EditorSnapshot(expression: [.number("1")], cursor: Cursor())
        let first = CalculationHistoryEntry(snapshot: snapshot, formulaText: "1", result: "1", angleUnit: "DEG", displayPrecision: 10)
        let second = CalculationHistoryEntry(snapshot: snapshot, formulaText: "2", result: "2", angleUnit: "DEG", displayPrecision: 10)
        try store.append(first)
        try store.append(second)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        var entries = try XCTUnwrap(json["entries"] as? [[String: Any]])
        entries[1]["id"] = entries[0]["id"]
        json["entries"] = entries
        let malformed = try JSONSerialization.data(withJSONObject: json)
        try malformed.write(to: url)
        for operation in [{ _ = try store.load() }, { _ = try store.search("1") }, { try store.append(first) }, { try store.append(second) }] {
            XCTAssertThrowsError(try operation()) { XCTAssertEqual($0 as? CalculationHistoryStore.Failure, .duplicateIdentifier) }
            XCTAssertEqual(try Data(contentsOf: url), malformed)
        }
    }
    func testRoundTripAndSearchAcrossInstances() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("data/history.json")
        let store = CalculationHistoryStore(fileURL: url)
        let snapshot = EditorSnapshot(expression: [.fraction([.number("2")], [.number("3")])], cursor: Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 1))
        let entry = CalculationHistoryEntry(snapshot: snapshot, formulaText: "2/3", result: "2/3", angleUnit: "RAD", displayPrecision: 20)
        try store.append(entry)
        let reopened = CalculationHistoryStore(fileURL: url)
        XCTAssertEqual(try reopened.load(), [entry])
        XCTAssertEqual(try reopened.search("2/3"), [entry])
        XCTAssertEqual(try reopened.search("missing"), [])
        try reopened.append(entry)
        XCTAssertEqual(try reopened.load().count, 1)
        let conflict = CalculationHistoryEntry(id: entry.id, createdAt: entry.createdAt, snapshot: snapshot, formulaText: "different", result: "1", angleUnit: "RAD", displayPrecision: 20)
        XCTAssertThrowsError(try reopened.append(conflict)) { XCTAssertEqual($0 as? CalculationHistoryStore.Failure, .duplicateIdentifier) }
        XCTAssertEqual(try reopened.load(), [entry])
    }

    func testLegacyEntriesAndInvalidVariableSnapshots() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("history.json")
        let store = CalculationHistoryStore(fileURL: url)
        let snapshot = EditorSnapshot(expression: [.variable("A")], cursor: Cursor())
        let legacy = CalculationHistoryEntry(snapshot: snapshot, formulaText: "A", result: "2", angleUnit: "DEG", displayPrecision: 10)
        try store.append(legacy)
        XCTAssertNil(try store.load().first?.variableBindings)
        let invalid = CalculationHistoryEntry(snapshot: snapshot, formulaText: "A", result: "2", angleUnit: "DEG", displayPrecision: 10, variableBindings: ["A": "1/0"])
        let before = try Data(contentsOf: url)
        XCTAssertThrowsError(try store.append(invalid))
        XCTAssertEqual(try Data(contentsOf: url), before)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: before) as? [String: Any])
        var entries = try XCTUnwrap(json["entries"] as? [[String: Any]])
        entries[0]["variableBindings"] = ["A": "1/0"]
        json["entries"] = entries
        let corrupted = try JSONSerialization.data(withJSONObject: json)
        try corrupted.write(to: url)
        XCTAssertThrowsError(try store.load())
        XCTAssertThrowsError(try store.append(legacy))
        XCTAssertEqual(try Data(contentsOf: url), corrupted)
    }

    func testRejectsInvalidApproximationWithoutOverwritingHistory() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("history.json")
        let store = CalculationHistoryStore(fileURL: url)
        let snapshot = EditorSnapshot(expression: [.number("1")], cursor: Cursor())
        let valid = CalculationHistoryEntry(snapshot: snapshot, formulaText: "1", result: "1", angleUnit: "DEG", displayPrecision: 10)
        try store.append(valid)
        let before = try Data(contentsOf: url)
        let invalid = CalculationHistoryEntry(snapshot: snapshot, formulaText: "1", result: "≈1", angleUnit: "DEG", displayPrecision: 10, approximateValue: "NaN")
        XCTAssertThrowsError(try store.append(invalid)) { XCTAssertEqual($0 as? CalculationHistoryStore.Failure, .invalidApproximation) }
        XCTAssertEqual(try Data(contentsOf: url), before)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: before) as? [String: Any])
        var entries = try XCTUnwrap(json["entries"] as? [[String: Any]])
        entries[0]["approximateValue"] = "NaN"
        json["entries"] = entries
        let corrupted = try JSONSerialization.data(withJSONObject: json)
        try corrupted.write(to: url)
        XCTAssertThrowsError(try store.load())
        XCTAssertThrowsError(try store.append(valid))
        XCTAssertEqual(try Data(contentsOf: url), corrupted)
    }

    func testHistoryVersionChangesOnlyForApproximateBindings() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("history.json")
        let store = CalculationHistoryStore(fileURL: url)
        let snapshot = EditorSnapshot(expression: [.variable("A")], cursor: Cursor())
        let exact = CalculationHistoryEntry(snapshot: snapshot, formulaText: "A", result: "2", angleUnit: "DEG", displayPrecision: 10, variableBindings: ["A": "2"])
        try store.append(exact)
        let initial = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        XCTAssertEqual(initial["version"] as? Int, 1)
        let approx = CalculationHistoryEntry(snapshot: snapshot, formulaText: "A", result: "≈1.25", angleUnit: "DEG", displayPrecision: 10, variableBindings: ["A": "≈1.25"], approximateValue: "1.25")
        try store.append(approx)
        var migrated = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        XCTAssertEqual(migrated["version"] as? Int, 2)
        XCTAssertEqual(try store.load(), [approx, exact])
        migrated["version"] = 1
        let malformed = try JSONSerialization.data(withJSONObject: migrated)
        try malformed.write(to: url)
        XCTAssertThrowsError(try store.load())
        XCTAssertThrowsError(try store.append(exact))
        XCTAssertEqual(try Data(contentsOf: url), malformed)
    }

    func testConcurrentInstancesDoNotLoseEntries() throws {
        final class FailureBox: @unchecked Sendable {
            private let lock = NSLock()
            private var errors: [String] = []
            func add(_ error: Error) { lock.withLock { errors.append(String(describing: error)) } }
            var count: Int { lock.withLock { errors.count } }
        }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("history.json")
        let failures = FailureBox()
        DispatchQueue.concurrentPerform(iterations: 40) { index in
            let entry = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number(String(index))], cursor: Cursor()), formulaText: String(index), result: String(index), angleUnit: "DEG", displayPrecision: 10)
            do { try CalculationHistoryStore(fileURL: url).append(entry) }
            catch { failures.add(error) }
        }
        XCTAssertEqual(failures.count, 0)
        XCTAssertEqual(try CalculationHistoryStore(fileURL: url).load().count, 40)
    }

    func testCorruptAndUnknownVersionsAreNeverOverwritten() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("history.json")
        let store = CalculationHistoryStore(fileURL: url)
        let entry = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number("1")], cursor: Cursor()), formulaText: "1", result: "1", angleUnit: "DEG", displayPrecision: 10)
        for payload in [Data("not json".utf8), Data("{\"version\":999,\"entries\":[]}".utf8)] {
            try payload.write(to: url)
            XCTAssertThrowsError(try store.append(entry))
            XCTAssertEqual(try Data(contentsOf: url), payload)
        }
    }

    func testMissingFileIsEmptyAndUnwritableDestinationFails() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        XCTAssertEqual(try CalculationHistoryStore(fileURL: root.appendingPathComponent("missing")).load(), [])
        let blocker = root.appendingPathComponent("file")
        let bytes = Data("keep".utf8)
        try bytes.write(to: blocker)
        let entry = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number("1")], cursor: Cursor()), formulaText: "1", result: "1", angleUnit: "DEG", displayPrecision: 10)
        XCTAssertThrowsError(try CalculationHistoryStore(fileURL: blocker.appendingPathComponent("history.json")).append(entry))
        XCTAssertEqual(try Data(contentsOf: blocker), bytes)
    }
}
