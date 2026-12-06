import XCTest
@testable import MathEditorCore

final class DerivativeExplanationTests: XCTestCase {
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
