import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class HistorySearchTests: XCTestCase {
    private func storedEntry(typing keys: [String]) async throws -> (CalculatorScreenModel, CalculationHistoryEntry, URL) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run {
            for key in keys { model.sendKey(key) }
        }
        let entry = try XCTUnwrap(store.load().first, "\(keys) did not produce a history entry")
        return (model, entry, root)
    }

    private func assertFoundByVisibleText(_ keys: [String], file: StaticString = #filePath, line: UInt = #line) async throws {
        let (model, entry, root) = try await storedEntry(typing: keys)
        defer { try? FileManager.default.removeItem(at: root) }
        let visible = HistoryEntryText.formula(for: entry)
        let found = await MainActor.run { model.historySearch(visible).map(\.id) }
        XCTAssertTrue(found.contains(entry.id), "shown as \(visible), searched text is \(entry.formulaText)", file: file, line: line)
    }

    func testTypedSumReadsAsTheRelaunchUITestExpects() async throws {
        let (_, entry, root) = try await storedEntry(typing: ["1", "2", "3", "+", "4", "5", "6", "="])
        defer { try? FileManager.default.removeItem(at: root) }
        XCTAssertEqual(HistoryEntryText.spoken(for: entry), "123+456 等于 579")
    }

    func testPlainSumIsFoundByWhatTheListShows() async throws {
        try await assertFoundByVisibleText(["2", "+", "3", "="])
    }

    func testSquareIsFoundByWhatTheListShows() async throws {
        try await assertFoundByVisibleText(["3", "x²", "="])
    }

    func testSquareRootIsFoundByWhatTheListShows() async throws {
        try await assertFoundByVisibleText(["√", "4", "="])
    }

    func testFractionWithSumBelowIsFoundByWhatTheListShows() async throws {
        try await assertFoundByVisibleText(["▭/▭", "6", "→", "1", "+", "2", "="])
    }

    func testTheStoredSpellingIsStillFound() async throws {
        let (model, entry, root) = try await storedEntry(typing: ["√", "4", "="])
        defer { try? FileManager.default.removeItem(at: root) }
        let found = await MainActor.run { model.historySearch("sqrt").map(\.id) }
        XCTAssertTrue(found.contains(entry.id))
    }

    func testAnUnrelatedSearchFindsNothing() async throws {
        let (model, _, root) = try await storedEntry(typing: ["√", "4", "="])
        defer { try? FileManager.default.removeItem(at: root) }
        let found = await MainActor.run { model.historySearch("999").count }
        XCTAssertEqual(found, 0)
    }
}
