import Foundation
import XCTest
@testable import MathEditorCore

final class HistorySyncMergeTests: XCTestCase {
    private let deviceA = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    private let deviceB = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
    private let recordID = UUID(uuidString: "10000000-0000-0000-0000-000000000001")!

    private func entry(_ id: UUID, _ result: String) -> CalculationHistoryEntry {
        CalculationHistoryEntry(id: id, createdAt: Date(timeIntervalSince1970: 10), snapshot: EditorSnapshot(expression: [.number("1")], cursor: Cursor()), formulaText: "1", result: result, angleUnit: "DEG", displayPrecision: 10)
    }

    private func record(_ counter: UInt64, _ device: UUID, _ result: String?) -> HistorySyncRecord {
        HistorySyncRecord(id: recordID, version: HistorySyncVersion(counter: counter, deviceID: device), entry: result.map { entry(recordID, $0) })
    }

    func testOfflineMergeConvergesAndPreservesDeletes() throws {
        let initial = record(1, deviceA, "1")
        let offlineA = record(2, deviceA, "2")
        let offlineB = record(2, deviceB, "3")
        let tombstone = record(3, deviceA, nil)
        XCTAssertEqual(try HistorySyncMerge.merge([offlineA], [offlineB]), [offlineB])
        XCTAssertEqual(try HistorySyncMerge.merge([offlineB], [offlineA]), [offlineB])
        XCTAssertEqual(try HistorySyncMerge.merge([initial, offlineA], [offlineB]), [offlineB])
        let merged = try HistorySyncMerge.merge([offlineA], [offlineB])
        XCTAssertEqual(try HistorySyncMerge.merge(merged, merged), merged)
        XCTAssertEqual(try HistorySyncMerge.merge(merged, [tombstone]), [tombstone])
        XCTAssertEqual(try HistorySyncMerge.merge([tombstone], [initial]), [tombstone])
        let restored = record(4, deviceB, "4")
        XCTAssertEqual(try HistorySyncMerge.merge([tombstone], [restored]), [restored])
        let first = try HistorySyncMerge.merge(try HistorySyncMerge.merge([initial], [offlineA]), [offlineB])
        let second = try HistorySyncMerge.merge([initial], try HistorySyncMerge.merge([offlineA], [offlineB]))
        XCTAssertEqual(first, second)
    }

    func testConflictsAndInvalidRecordsAreRejected() throws {
        let original = record(1, deviceA, "1")
        let conflict = record(1, deviceA, "different")
        let newer = record(2, deviceA, "2")
        XCTAssertThrowsError(try HistorySyncMerge.merge([original, newer], [conflict])) {
            XCTAssertEqual($0 as? HistorySyncMerge.Failure, .conflictingVersion)
        }
        XCTAssertThrowsError(try HistorySyncMerge.merge([record(0, deviceA, "1")], [])) {
            XCTAssertEqual($0 as? HistorySyncMerge.Failure, .invalidVersion)
        }
        let otherID = UUID(uuidString: "20000000-0000-0000-0000-000000000002")!
        let mismatch = HistorySyncRecord(id: recordID, version: HistorySyncVersion(counter: 1, deviceID: deviceA), entry: entry(otherID, "1"))
        XCTAssertThrowsError(try HistorySyncMerge.merge([mismatch], [])) {
            XCTAssertEqual($0 as? HistorySyncMerge.Failure, .mismatchedIdentifier)
        }
        let invalidEntry = CalculationHistoryEntry(id: recordID, snapshot: EditorSnapshot(expression: [.number("1")], cursor: Cursor()), formulaText: "1", result: "1", angleUnit: "DEG", displayPrecision: 10, variableBindings: ["Z": "1"])
        let invalid = HistorySyncRecord(id: recordID, version: HistorySyncVersion(counter: 1, deviceID: deviceA), entry: invalidEntry)
        XCTAssertThrowsError(try HistorySyncMerge.merge([invalid], [])) {
            XCTAssertEqual($0 as? HistorySyncMerge.Failure, .invalidEntry)
        }
        let invalidApproximation = CalculationHistoryEntry(id: recordID, snapshot: EditorSnapshot(expression: [.number("1")], cursor: Cursor()), formulaText: "1", result: "1", angleUnit: "DEG", displayPrecision: 10, approximateValue: "NaN")
        let malformed = HistorySyncRecord(id: recordID, version: HistorySyncVersion(counter: 1, deviceID: deviceA), entry: invalidApproximation)
        XCTAssertThrowsError(try HistorySyncMerge.merge([malformed], [])) {
            XCTAssertEqual($0 as? HistorySyncMerge.Failure, .invalidEntry)
        }
    }

    func testStableOrderingAndCodableRoundTrip() throws {
        let otherID = UUID(uuidString: "20000000-0000-0000-0000-000000000002")!
        let second = HistorySyncRecord(id: otherID, version: HistorySyncVersion(counter: 1, deviceID: deviceB), entry: entry(otherID, "2"))
        let merged = try HistorySyncMerge.merge([second], [record(1, deviceA, "1")])
        XCTAssertEqual(merged.map(\.id), [recordID, otherID])
        let decoded = try JSONDecoder().decode([HistorySyncRecord].self, from: JSONEncoder().encode(merged))
        XCTAssertEqual(decoded, merged)
    }
}
