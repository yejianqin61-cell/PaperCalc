import XCTest
@testable import MathEditorCore

final class LinearRationalEquationTests: XCTestCase {
    private func equation(_ top: [FormulaNode], _ bottom: [FormulaNode], reversed: Bool = false) -> EditorSnapshot {
        let fraction = FormulaNode.fraction(top, bottom)
        return EditorSnapshot(expression: reversed ? [.number("0"), .operatorSymbol("="), fraction] : [fraction, .operatorSymbol("="), .number("0")], cursor: Cursor())
    }
    func testCASReferencesAndExcludedCandidate() throws {
        for (numerator, denominator) in [("1", "2"), ("2", "3"), ("3", "5")] {
            let top: [FormulaNode] = [.variable("x"), .operatorSymbol("-"), .number(numerator)]
            let bottom: [FormulaNode] = [.variable("x"), .operatorSymbol("-"), .number(denominator)]
            for reversed in [false, true] {
                XCTAssertEqual(try LinearRationalEquation.solve(equation(top, bottom, reversed: reversed)), "x = \(numerator)")
            }
            XCTAssertEqual(try LinearRationalEquation.solve(equation(top, top)), "无实数解")
        }
    }
    func testWholeParenthesesAndUnclosedInput() throws {
        let top: [FormulaNode] = [.variable("x"), .operatorSymbol("-"), .number("1")]
        let bottom: [FormulaNode] = [.variable("x"), .operatorSymbol("-"), .number("2")]
        let wrapped = equation([.paren(top, close: .real)], [.paren(bottom, close: .real)])
        XCTAssertEqual(try LinearRationalEquation.solve(wrapped), "x = 1")
        let unclosed = equation([.paren(top, close: .ghost)], bottom)
        XCTAssertFalse(LinearRationalEquation.isCandidate(unclosed))
        let nestedDenominator = equation(top, [.paren([.fraction([.number("1")], [.variable("x")])], close: .real)])
        XCTAssertFalse(LinearRationalEquation.isCandidate(nestedDenominator))
    }
    func testFractionalRootAndUnsupportedDomains() throws {
        let top: [FormulaNode] = [.number("2"), .variable("x"), .operatorSymbol("-"), .number("1")]
        XCTAssertEqual(try LinearRationalEquation.solve(equation(top, [.variable("x"), .operatorSymbol("+"), .number("1")])), "x = 1/2")
        XCTAssertThrowsError(try LinearRationalEquation.solve(equation(top, [.number("0")])))
        XCTAssertThrowsError(try LinearRationalEquation.solve(equation([.number("0")], [.variable("x")])))
        XCTAssertThrowsError(try LinearRationalEquation.solve(equation(top, [.fraction([.number("1")], [.variable("x")])])))
        let quadratic = equation([.power([.variable("x")], [.number("2")])], [.number("2")])
        XCTAssertFalse(LinearRationalEquation.isCandidate(quadratic))
        XCTAssertFalse(LinearRationalEquation.isCandidate(equation([.variable("x"), .operatorSymbol("*"), .variable("x")], [.number("2")])))
    }
}
