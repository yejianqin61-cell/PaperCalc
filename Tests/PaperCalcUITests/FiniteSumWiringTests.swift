import XCTest
import Foundation
import MathEditorCore
@testable import PaperCalcUI

final class FiniteSumWiringTests: XCTestCase {
    func testEditorSumOfPiMultiples() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let history = CalculationHistoryStore(fileURL: folder.appendingPathComponent("history.json"))
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: history) }
        await MainActor.run { for key in ["Σ", "k", "=", "1", "→", "3", "→", "k", "π", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(model.calculationResult, "6π") }
        XCTAssertEqual(try history.load().first?.result, "6π")
        let reopened = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { _ in
                "37.69911184307751886155172059935403461037"
            }, historyStore: history)
        }
        let snapshot = await MainActor.run { () -> EditorSnapshot in
            reopened.sendKey("ANS")
            XCTAssertNil(reopened.answerError)
            return reopened.snapshot
        }
        XCTAssertEqual(try ExactCalculation.piMultiple(for: snapshot).piMultipleExact, "6π")
        await MainActor.run { for key in ["*", "2", "="] { reopened.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(reopened.calculationResult, "12π") }
        XCTAssertEqual(try history.load().first?.result, "12π")
    }
    func testEditorSumWithExactRadicalSavesResult() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let history = CalculationHistoryStore(fileURL: folder.appendingPathComponent("history.json"))
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: history) }
        await MainActor.run { for key in ["Σ", "k", "=", "1", "→", "3", "→", "√", "k", "x²", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(model.calculationResult, "6") }
        XCTAssertEqual(try history.load().first?.result, "6")
    }
    func testEditorFiniteSum() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let history = CalculationHistoryStore(fileURL: folder.appendingPathComponent("history.json"))
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: history) }
        await MainActor.run { for key in ["Σ", "k", "=", "1", "→", "3", "→", "k", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(model.calculationResult, "6") }
        XCTAssertEqual(try history.load().first?.result, "6")
    }

    func testRationalSumCanToggleDisplay() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run { for key in ["Σ", "k", "=", "1", "→", "3", "→", "1", "▭/▭", "k", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "11/6")
            XCTAssertTrue(model.canToggleCalculationFormat)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "1.833333333")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "11/6")
        }
    }
}
