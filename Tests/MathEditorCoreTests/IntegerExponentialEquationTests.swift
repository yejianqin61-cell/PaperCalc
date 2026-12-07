import XCTest
@testable import MathEditorCore

final class IntegerExponentialEquationTests: XCTestCase {
    private func equation(_ base: String, _ target: [FormulaNode], reversed: Bool = false) -> EditorSnapshot {
        let power = FormulaNode.power([.number(base)], [.variable("x")])
        return EditorSnapshot(expression: reversed ? target + [.operatorSymbol("="), power] : [power, .operatorSymbol("=")] + target, cursor: Cursor())
    }
    func testCASReferencesAndSwappedSides() throws {
        for reversed in [false, true] {
            XCTAssertEqual(try IntegerExponentialEquation.solve(equation("2", [.number("8")], reversed: reversed)), "x = 3")
            XCTAssertEqual(try IntegerExponentialEquation.solve(equation("3", [.number("81")], reversed: reversed)), "x = 4")
        }
    }
    func testZeroNegativeAndReciprocalTargets() throws {
        XCTAssertEqual(try IntegerExponentialEquation.solve(equation("2", [.fraction([.number("1")], [.number("8")])])), "x = -3")
        XCTAssertEqual(try IntegerExponentialEquation.solve(equation("2", [.number("1")])), "x = 0")
        XCTAssertEqual(try IntegerExponentialEquation.solve(equation("2", [.number("0")])), "无实数解")
        XCTAssertEqual(try IntegerExponentialEquation.solve(equation("2", [.operatorSymbol("-"), .number("2")])), "无实数解")
        XCTAssertThrowsError(try IntegerExponentialEquation.solve(equation("2", [.number("3")]))) { XCTAssertEqual($0 as? ExactCalculation.Failure, .unsupported) }
        XCTAssertThrowsError(try IntegerExponentialEquation.solve(equation("2", [.fraction([.number("2")], [.number("3")])])))
        XCTAssertFalse(IntegerExponentialEquation.isCandidate(equation("1", [.number("1")])))
    }
}
