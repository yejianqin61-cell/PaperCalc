import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class LinearEquationWiringTests: XCTestCase {
    func testVariablesOnBothSidesThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in
                expression == "((2*x)+(1)-((1*x)+(3)))" ? ["2"] : []
            })
        }
        await MainActor.run { for key in ["2", "x", "+", "1", "=", "x", "+", "3", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = 2"); XCTAssertEqual(model.equationExplanation?.count, 3) }
    }

    func testEqualCoefficientsClassifiedWithoutSolver() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in XCTFail("equal coefficients must not reach solver"); return [] }) }
        await MainActor.run { for key in ["x", "+", "1", "=", "x", "+", "1", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(model.calculationResult, "无穷多解"); XCTAssertEqual(model.equationExplanation?.count, 3) }
    }
    func testTwoDigitEquationThroughEditor() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["-2"] }) }
        await MainActor.run { for key in ["1", "2", "x", "+", "3", "4", "=", "1", "0", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x = -2"); XCTAssertEqual(model.equationExplanation?.count, 3) }
    }
    func testZeroCoefficientShowsCorrectClassificationAndSteps() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in XCTFail("zero coefficient must not reach polynomial solver"); return [] }) }
        await MainActor.run { for key in ["0", "x", "+", "2", "=", "2", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "无穷多解")
            XCTAssertEqual(model.equationExplanation?.count, 3)
            model.sendKey("AC")
            for key in ["0", "x", "+", "2", "=", "3", "="] { model.sendKey(key) }
        }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(model.calculationResult, "无解"); XCTAssertEqual(model.equationExplanation?.count, 3) }
    }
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
