import XCTest
@testable import MathEditorCore

final class DerivativeExplanationTests: XCTestCase {
    func testVariableAndConstantsRequireMatchingKernelResults() throws {
        for node: FormulaNode in [.number("5"), .number("0.5"), .variable("e"), .variable("pi"), .variable("π")] {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [node])], cursor: Cursor())
            XCTAssertEqual(DerivativeExplanation.steps(for: snapshot, kernelResult: "0")?.count, 2)
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "1"))
        }
        let x = EditorSnapshot(expression: [.derivative(variable: "x", body: [.variable("x")])], cursor: Cursor())
        XCTAssertEqual(DerivativeExplanation.steps(for: x, kernelResult: "1")?.count, 2)
        XCTAssertNil(DerivativeExplanation.steps(for: x, kernelResult: "0"))
        let invalid = EditorSnapshot(expression: [.derivative(variable: "x", body: [.number("1..2")])], cursor: Cursor())
        XCTAssertNil(DerivativeExplanation.steps(for: invalid, kernelResult: "0"))
    }
    private func power(_ n: String) -> EditorSnapshot {
        EditorSnapshot(expression: [.derivative(variable: "x", body: [.power([.variable("x")], [.number(n)])])], cursor: Cursor())
    }

    func testPowerStepsRequireMatchingKernelResult() throws {
        let steps = try XCTUnwrap(DerivativeExplanation.steps(for: power("3"), kernelResult: "3*x**2"))
        XCTAssertEqual(steps.count, 3)
        XCTAssertTrue(steps[0].contains("幂函数求导公式"))
        XCTAssertTrue(steps[1].contains("n = 3"))
        XCTAssertTrue(steps[2].contains("3x^(2)"))
        XCTAssertNil(DerivativeExplanation.steps(for: power("3"), kernelResult: "3*x"))
        XCTAssertNil(DerivativeExplanation.steps(for: power("0"), kernelResult: "0"))
        XCTAssertNil(DerivativeExplanation.steps(for: power("17"), kernelResult: "17*x**16"))
        let other = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function("sin", [.variable("x")], close: .real)])], cursor: Cursor())
        XCTAssertNil(DerivativeExplanation.steps(for: other, kernelResult: "cos(x)"))
    }
}
