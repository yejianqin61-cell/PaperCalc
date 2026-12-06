import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class CubicEquationWiringTests: XCTestCase {
    func testRadicalCubicFromEditorKeys() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["sqrt(2)", "0", "-sqrt(2)"] }) }
        let keys = ["x", "(", "x", "x²", "-", "2", ")", "=", "0", "="]
        await MainActor.run { for key in keys { model.sendKey(key) } }
        for _ in 0..<100 {
            if let result = await MainActor.run(body: { model.calculationResult }) {
                XCTAssertEqual(result, "x = -sqrt(2), 0, sqrt(2)")
                let steps = await MainActor.run { model.equationExplanation }
                XCTAssertTrue(steps?.contains { $0.contains("精确除法") } == true)
                return
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTFail("radical cubic equation did not finish")
    }
    func testCubicFromEditorKeys() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["1", "2", "3"] }) }
        let keys = ["(", "x", "-", "1", ")", "(", "x", "-", "2", ")", "(", "x", "-", "3", ")", "=", "0", "="]
        await MainActor.run { for key in keys { model.sendKey(key) } }
        for _ in 0..<100 {
            if let result = await MainActor.run(body: { model.calculationResult }) {
                XCTAssertEqual(result, "x = 1, 2, 3")
                let steps = await MainActor.run { model.equationExplanation }
                XCTAssertTrue(steps?.contains { $0.contains("精确除法") } == true)
                return
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTFail("cubic equation did not finish")
    }
    func testCubicThroughEditorAndRejectsIncompleteBackendRoots() async throws {
        let x = FormulaNode.variable("x")
        func factor(_ number: String) -> FormulaNode { .paren([x, .operatorSymbol("-"), .number(number)], close: .real) }
        let snapshot = EditorSnapshot(expression: [factor("1"), factor("2"), factor("3"), .operatorSymbol("="), .number("0")], cursor: Cursor())
        let entry = CalculationHistoryEntry(snapshot: snapshot, formulaText: "(x−1)(x−2)(x−3)=0", result: "", angleUnit: "DEG", displayPrecision: 10)
        for (returned, expected) in [(["3", "1", "2"], "x = 1, 2, 3"), (["1", "2"], "暂不支持此算式")] {
            let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in returned }) }
            await MainActor.run { model.restoreHistory(entry); model.sendKey("=") }
            for _ in 0..<100 {
                if let result = await MainActor.run(body: { model.calculationResult }) {
                    XCTAssertEqual(result, expected)
                    if returned.count != 3 {
                        let steps = await MainActor.run { model.equationExplanation }
                        XCTAssertNil(steps)
                    }
                    break
                }
                try await Task.sleep(for: .milliseconds(20))
            }
            let finalResult = await MainActor.run { model.calculationResult }
            XCTAssertNotNil(finalResult)
        }
    }
}
