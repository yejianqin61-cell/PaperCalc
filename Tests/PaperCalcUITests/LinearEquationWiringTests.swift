import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class LinearEquationWiringTests: XCTestCase {
    func testImplicitCoefficientThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["3"] })
        }
        await MainActor.run { for key in ["x", "=", "3", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = 3"); XCTAssertEqual(model.equationExplanation?.count, 3) }
    }
    func testEquationInputSolutionAndExplanation() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, variable in
                XCTAssertEqual(expression, "((2*x)+(3)-(4))")
                XCTAssertEqual(variable, "x")
                return ["1/2"]
            })
        }
        await MainActor.run { for key in ["2", "x", "+", "3", "=", "4", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = 1/2")
            XCTAssertEqual(model.equationExplanation?.count, 3)
            model.sendKey("AC")
            XCTAssertNil(model.equationExplanation)
        }
    }

    func testWrongKernelRootIsRejected() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["2"] }) }
        await MainActor.run { for key in ["2", "x", "+", "3", "=", "4", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(model.calculationResult, "暂不支持此算式"); XCTAssertNil(model.equationExplanation) }
    }
}
