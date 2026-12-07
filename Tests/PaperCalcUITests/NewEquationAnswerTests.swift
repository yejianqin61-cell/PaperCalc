import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class NewEquationAnswerTests: XCTestCase {
    private func equation(_ left: FormulaNode, _ right: FormulaNode) -> EditorSnapshot {
        EditorSnapshot(expression: [left, .operatorSymbol("="), right], cursor: Cursor())
    }
    func testNewSingleRootsSurviveRestartAndCanBeReused() async throws {
        let x = FormulaNode.variable("x")
        let cases: [(EditorSnapshot, String)] = [
            (equation(.fraction([x, .operatorSymbol("-"), .number("1")], [x, .operatorSymbol("-"), .number("2")]), .number("0")), "1"),
            (equation(.radical(index: nil, radicand: [.number("2"), x, .operatorSymbol("+"), .number("1")]), .number("2")), "3/2"),
            (equation(.abs([x, .operatorSymbol("-"), .number("1")], close: .real), .number("0")), "1"),
            (equation(.power([.number("2")], [x]), .number("8")), "3"),
            (equation(.power([.variable("e")], [x]), .power([.variable("e")], [.number("2")])), "2")
        ]
        for (snapshot, rootValue) in cases {
            let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: directory) }
            let history = CalculationHistoryStore(fileURL: directory.appendingPathComponent("history.json"))
            let entry = CalculationHistoryEntry(snapshot: snapshot, formulaText: "equation", result: "", angleUnit: "DEG", displayPrecision: 10)
            let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: history) }
            await MainActor.run { model.restoreHistory(entry); model.sendKey("=") }
            await waitForCalculationState { model.calculationResult == "x = \(rootValue)" }
            await MainActor.run { XCTAssertEqual(model.calculationResult, "x = \(rootValue)") }
            let restarted = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: history) }
            await MainActor.run { restarted.sendKey("ANS"); restarted.sendKey("=") }
            try await Task.sleep(for: .milliseconds(100))
            await MainActor.run {
                XCTAssertNil(restarted.answerError)
                XCTAssertEqual(restarted.calculationResult, rootValue)
            }
        }
    }
    func testFractionalRootCanToggleDecimal() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run { for key in ["√", "2", "x", "+", "1", "→", "方程＝", "2", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = 3/2" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = 3/2")
            XCTAssertTrue(model.equationExplanation?.joined().contains("两侧平方") == true)
            XCTAssertTrue(model.canToggleCalculationFormat)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x ≈ 1.5")
            XCTAssertTrue(model.equationExplanation?.joined().contains("两侧平方") == true)
        }
    }
    func testForgedHistoryRootIsNotReused() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let history = CalculationHistoryStore(fileURL: directory.appendingPathComponent("history.json"))
        let snapshot = equation(.radical(index: nil, radicand: [.variable("x")]), .number("2"))
        try history.append(CalculationHistoryEntry(snapshot: snapshot, formulaText: "sqrt(x)=2", result: "x = 5", angleUnit: "DEG", displayPrecision: 10))
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: history) }
        await MainActor.run {
            model.sendKey("ANS")
            XCTAssertEqual(model.answerError, "此结果暂不支持 ANS")
        }
    }
    func testAbsoluteFractionalRootsToggleAndPreserveOrder() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run { for key in ["|x|", "3", "x", "|x|", "方程＝", "1", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = -1/3, 1/3" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = -1/3, 1/3")
            XCTAssertTrue(model.equationExplanation?.joined().contains("两个分支") == true)
            XCTAssertTrue(model.canToggleCalculationFormat)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x ≈ -0.3333333333, 0.3333333333")
            XCTAssertTrue(model.equationExplanation?.joined().contains("两个分支") == true)
            model.setDisplayPrecision(15)
            XCTAssertEqual(model.calculationResult, "x ≈ -0.333333333333333, 0.333333333333333")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x = -1/3, 1/3")
            model.sendKey("AC")
            model.sendKey("ANS")
            XCTAssertEqual(model.answerError, "此结果暂不支持 ANS")
        }
    }
    func testMultipleRootsAreNotASingleAnswer() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run { for key in ["|x|", "x", "|x|", "方程＝", "3", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x = -3, 3" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = -3, 3")
            model.sendKey("AC")
            model.sendKey("ANS")
            XCTAssertEqual(model.answerError, "此结果暂不支持 ANS")
        }
    }
}
