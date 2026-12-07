import XCTest
@testable import MathEditorCore

final class PolynomialExpansionRequestTests: XCTestCase {
    func testCompilesRationalPolynomial() throws {
        let sum: [FormulaNode] = [.variable("x"), .operatorSymbol("+"), .number("1")]
        let snapshot = EditorSnapshot(expression: [.power(sum, [.number("2")]), .operatorSymbol("/"), .number("2")], cursor: Cursor())
        let request = try PolynomialExpansionRequest.compile(snapshot)
        XCTAssertTrue(request.expression.contains("x"))
        XCTAssertTrue(request.expression.contains("^2"))
        XCTAssertTrue(request.expression.contains("/2"))
    }

    func testRejectsUnboundedOrNonPolynomialExpressions() {
        let x = FormulaNode.variable("x")
        let cases: [[FormulaNode]] = [[], [.variable("y")], [.function("sin", [x], close: .real)],
            [.fraction([.number("1")], [x])], [.fraction([x], [.number("0")])],
            [.power([x], [.number("17")])], [.power([x], [.operatorSymbol("-"), .number("1")])]]
        for expression in cases {
            XCTAssertThrowsError(try PolynomialExpansionRequest.compile(EditorSnapshot(expression: expression, cursor: Cursor())), "\(expression)")
        }
    }
}
