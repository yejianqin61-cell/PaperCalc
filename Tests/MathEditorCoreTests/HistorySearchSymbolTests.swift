import Foundation
import XCTest
@testable import MathEditorCore

final class HistorySearchSymbolTests: XCTestCase {
    func testOrdinaryWordSpacingRemainsSignificant() {
        let entry = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [], cursor: Cursor()), formulaText: "alpha beta", result: "gamma delta", angleUnit: "DEG", displayPrecision: 10)
        XCTAssertEqual(HistorySearch.filter([entry], query: "alpha beta"), [entry])
        XCTAssertTrue(HistorySearch.filter([entry], query: "alphabeta").isEmpty)
        XCTAssertTrue(HistorySearch.filter([entry], query: "gamma  delta").isEmpty)
    }

    func testFullWidthOperatorsInStoredTextAndQuery() {
        let entry = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [], cursor: Cursor()), formulaText: "1 ＋ 2 ＝ 3", result: "3", angleUnit: "DEG", displayPrecision: 10)
        XCTAssertEqual(HistorySearch.filter([entry], query: "1+2=3"), [entry])
        XCTAssertEqual(HistorySearch.filter([entry], query: "1 ＋ 2 ＝ 3"), [entry])
    }

    func testOperatorSpellingsAcrossHistoryBackends() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let stores: [any CalculationHistoryAccess] = [
            CalculationHistoryStore(fileURL: root.appendingPathComponent("plain.json")),
            try JournaledHistoryStore.local(historyURL: root.appendingPathComponent("journaled.json"), journalURL: root.appendingPathComponent("pending.json")),
            HistorySyncReplicaStore(fileURL: root.appendingPathComponent("replica.json"), deviceID: UUID())
        ]
        let snapshot = EditorSnapshot(expression: [.number("1")], cursor: Cursor())
        let first = CalculationHistoryEntry(snapshot: snapshot, formulaText: "SIN(8−2)×3÷2", result: "−9/2", angleUnit: "DEG", displayPrecision: 10)
        let second = CalculationHistoryEntry(snapshot: snapshot, formulaText: "A-7*2/3", result: "7÷3", angleUnit: "DEG", displayPrecision: 10)
        for store in stores {
            try store.append(first)
            try store.append(second)
            for query in ["sin(8-2)*3/2", "−9÷2", "  Sin(8−2)  ", "sin(8 - 2) * 3 / 2", "sin(8 － 2) ＊ 3 ／ 2"] {
                XCTAssertEqual(try store.search(query), [first], "query: \(query)")
            }
            for query in ["a − 7 × 2 ÷ 3", "7 / 3"] {
                XCTAssertEqual(try store.search(query), [second], "query: \(query)")
            }
            XCTAssertTrue(try store.search("8 + 2").isEmpty)
            XCTAssertTrue(try store.search("8 ＋ 2").isEmpty)
            XCTAssertEqual(Set(try store.search(" ").map(\.id)), Set([first.id, second.id]))
            let loaded = try store.load()
            XCTAssertEqual(loaded.count, 2)
            XCTAssertTrue(loaded.contains(first))
            XCTAssertTrue(loaded.contains(second))
        }
    }
}
