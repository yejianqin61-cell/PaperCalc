import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class NumericExponentialIntegralWiringTests: XCTestCase {
    func testComplexExponentialInputRoutesToBackground() async {
        let x = FormulaNode.variable("x")
        let term = FormulaNode.power([x, .operatorSymbol("+"), .number("1")], [.number("16")])
        let sum = (0..<50).flatMap { $0 == 0 ? [term] : [.operatorSymbol("+"), term] }
        let body: [FormulaNode] = [.power([.variable("e")], [.paren(sum, close: .real)])]
        let snapshot = EditorSnapshot(expression: [.integral(lower: [.number("0")], upper: [.number("1")], body: body, variable: "x")], cursor: Cursor())
        let entry = CalculationHistoryEntry(snapshot: snapshot, formulaText: "test", result: "0", angleUnit: "DEG", displayPrecision: 10)
        await MainActor.run {
            let scheduler = CalculationScheduler()
            let model = CalculatorScreenModel(enableAnimation: false, calculationScheduler: scheduler)
            model.restoreHistory(entry)
            XCTAssertEqual(scheduler.state, .working)
            scheduler.cancel()
        }
    }
    func testExponentialIntegralHistoryAndAnswerSurviveRestart() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let first = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run { for key in ["∫", "0", "→", "1", "→", "eˣ", "x"] { first.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(try store.load().isEmpty)
        await MainActor.run { first.sendKey("=") }
        try await Task.sleep(for: .milliseconds(100))
        let entries = try store.load()
        XCTAssertEqual(entries.count, 1)
        let entry = try XCTUnwrap(entries.first)
        XCTAssertEqual(entry.result, "≈1.718281828")
        let saved = try XCTUnwrap(entry.approximateValue)
        XCTAssertEqual(try XCTUnwrap(Double(saved)), 1.7182818284590452, accuracy: 1e-14)
        let expectedProgram = "#\(saved),~,#1,+"
        let reopened = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                program == expectedProgram ? "2.71828182845905" : "999"
            }, historyStore: store)
        }
        await MainActor.run { for key in ["ANS", "+", "1", "="] { reopened.sendKey(key) } }
        await waitForCalculationState { reopened.calculationResult == "≈2.718281828" }
        await MainActor.run { XCTAssertEqual(reopened.calculationResult, "≈2.718281828") }
    }
    func testExponentialIntegralFromEditor() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run { for key in ["∫", "0", "→", "1", "→", "eˣ", "x", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "≈1.718281828" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈1.718281828") }
    }
}
