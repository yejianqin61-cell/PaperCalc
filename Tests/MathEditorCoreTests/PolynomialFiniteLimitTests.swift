import XCTest
@testable import MathEditorCore

final class PolynomialFiniteLimitTests: XCTestCase {
    func testCancellationAvoidsDerivativeCoefficientOverflow() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let term: [FormulaNode] = [.number("9223372036854775807"), square]
        let quotient = EditorSnapshot(expression: [.fraction(term, term)], cursor: Cursor())
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(quotient, approaching: "0"), "1")
    }
    func testPolynomialQuotientsAndRemovableSingularities() throws {
        let x = FormulaNode.variable("x")
        let xMinusOne: [FormulaNode] = [x, .operatorSymbol("-"), .number("1")]
        let squared = FormulaNode.power([x], [.number("2")])
        let numerator: [FormulaNode] = [squared, .operatorSymbol("-"), .number("1")]
        let quotient = EditorSnapshot(expression: [.fraction(numerator, xMinusOne)], cursor: Cursor())
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(quotient, approaching: "1"), "2")
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(quotient, approaching: "2"), "3")
        let repeated = EditorSnapshot(expression: [.fraction([.power(xMinusOne, [.number("3")])], [.power(xMinusOne, [.number("2")])])], cursor: Cursor())
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(repeated, approaching: "1"), "0")
        let pole = EditorSnapshot(expression: [.fraction(xMinusOne, [.power(xMinusOne, [.number("2")])])], cursor: Cursor())
        XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(pole, approaching: "1")) {
            XCTAssertEqual($0 as? PolynomialFiniteLimit.Failure, .pole)
        }
        let zeroDenominator = EditorSnapshot(expression: [.fraction([.number("0")], [x, .operatorSymbol("-"), x])], cursor: Cursor())
        XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(zeroDenominator, approaching: "1"))
    }
    func testExactFiniteLimits() throws {
        let x = FormulaNode.variable("x")
        let polynomial = EditorSnapshot(expression: [.power([x, .operatorSymbol("+"), .number("1")], [.number("2")])], cursor: Cursor())
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(polynomial, approaching: "1/2"), "9/4")
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(polynomial, approaching: "-2"), "1")
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(polynomial, approaching: "0.0"), "1")
        let constant = EditorSnapshot(expression: [.number("7")], cursor: Cursor())
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(constant, approaching: "9223372036854775807"), "7")
    }

    func testRejectsUnsupportedOrInvalidInputs() {
        let x = FormulaNode.variable("x")
        let unsupported = EditorSnapshot(expression: [.fraction([.number("1")], [x])], cursor: Cursor())
        XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(unsupported, approaching: "0"))
        let invalid = EditorSnapshot(expression: [.fraction([x], [.number("0")])], cursor: Cursor())
        XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(invalid, approaching: "0"))
        let valid = EditorSnapshot(expression: [x], cursor: Cursor())
        for point in ["", "1/0", "infinity", "x"] {
            XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(valid, approaching: point), point)
        }
    }
}
