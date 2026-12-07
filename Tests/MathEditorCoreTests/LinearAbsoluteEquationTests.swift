import XCTest
@testable import MathEditorCore

final class LinearAbsoluteEquationTests: XCTestCase {
    private func equation(_ body: [FormulaNode], _ target: [FormulaNode], reversed: Bool = false, close: CloseState = .real) -> EditorSnapshot {
        let absolute = FormulaNode.abs(body, close: close)
        return EditorSnapshot(expression: reversed ? target + [.operatorSymbol("="), absolute] : [absolute, .operatorSymbol("=")] + target, cursor: Cursor())
    }
    func testCASReferencesAndSwappedSides() throws {
        for reversed in [false, true] {
            XCTAssertEqual(try LinearAbsoluteEquation.solve(equation([.variable("x")], [.number("3")], reversed: reversed)), "x = -3, 3")
            XCTAssertEqual(try LinearAbsoluteEquation.solve(equation([.variable("x"), .operatorSymbol("-"), .number("2")], [.number("5")], reversed: reversed)), "x = -3, 7")
        }
    }
    func testZeroNegativeTargetAndNegativeSlope() throws {
        let body: [FormulaNode] = [.operatorSymbol("-"), .number("2"), .variable("x"), .operatorSymbol("+"), .number("1")]
        XCTAssertEqual(try LinearAbsoluteEquation.solve(equation(body, [.number("3")])), "x = -1, 2")
        XCTAssertEqual(try LinearAbsoluteEquation.solve(equation(body, [.number("0")])), "x = 1/2")
        XCTAssertEqual(try LinearAbsoluteEquation.solve(equation(body, [.operatorSymbol("-"), .number("1")])), "无实数解")
        XCTAssertFalse(LinearAbsoluteEquation.isCandidate(equation(body, [.number("1")], close: .ghost)))
        XCTAssertFalse(LinearAbsoluteEquation.isCandidate(equation([.power([.variable("x")], [.number("2")])], [.number("1")])))
    }
}
