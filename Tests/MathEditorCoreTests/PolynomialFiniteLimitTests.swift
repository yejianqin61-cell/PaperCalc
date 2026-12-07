import XCTest
@testable import MathEditorCore

final class PolynomialFiniteLimitTests: XCTestCase {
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
