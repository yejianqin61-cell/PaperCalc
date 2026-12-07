import XCTest
@testable import MathEditorCore

final class SameBaseExponentialEquationTests: XCTestCase {
    private func power(_ base: FormulaNode, _ exponent: [FormulaNode]) -> FormulaNode { .power([base], exponent) }
    private func equation(_ left: FormulaNode, _ right: FormulaNode) -> EditorSnapshot {
        EditorSnapshot(expression: [left, .operatorSymbol("="), right], cursor: Cursor())
    }
    func testNaturalExponentCASExampleAndSwappedSides() throws {
        let variable = power(.variable("e"), [.variable("x")])
        let constant = power(.variable("e"), [.number("2")])
        XCTAssertEqual(try SameBaseExponentialEquation.solve(equation(variable, constant)), "x = 2")
        XCTAssertEqual(try SameBaseExponentialEquation.solve(equation(constant, variable)), "x = 2")
    }
    func testRationalRootAndBaseRestrictions() throws {
        let linear: [FormulaNode] = [.number("2"), .variable("x"), .operatorSymbol("+"), .number("1")]
        let half: [FormulaNode] = [.fraction([.number("1")], [.number("2")])]
        XCTAssertEqual(try SameBaseExponentialEquation.solve(equation(power(.number("3"), linear), power(.number("3"), half))), "x = -1/4")
        XCTAssertFalse(SameBaseExponentialEquation.isCandidate(equation(power(.number("1"), [.variable("x")]), power(.number("1"), [.number("2")]))))
        XCTAssertFalse(SameBaseExponentialEquation.isCandidate(equation(power(.number("2"), [.variable("x")]), power(.number("3"), [.number("2")]))))
        XCTAssertFalse(SameBaseExponentialEquation.isCandidate(equation(power(.variable("e"), [.power([.variable("x")], [.number("2")])]), power(.variable("e"), [.number("1")]))))
    }
}
