import XCTest
@testable import MathEditorCore

final class PolynomialExpansionRequestTests: XCTestCase {
    func testCancelledConstantDivisors() throws {
        let x = FormulaNode.variable("x")
        let divisor: [FormulaNode] = [x, .operatorSymbol("-"), x, .operatorSymbol("+"), .number("2")]
        for nodes: [FormulaNode] in [[.fraction([x], divisor)], [x, .operatorSymbol("/"), .paren(divisor, close: .real)]] {
            XCTAssertNoThrow(try PolynomialExpansionRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor())))
        }
    }
    func testDegreeLimitAcrossImplicitFactors() throws {
        let factor = FormulaNode.paren([.variable("x"), .operatorSymbol("+"), .number("1")], close: .real)
        let allowed = EditorSnapshot(expression: Array(repeating: factor, count: 16), cursor: Cursor())
        XCTAssertNoThrow(try PolynomialExpansionRequest.compile(allowed))
        let rejected = EditorSnapshot(expression: Array(repeating: factor, count: 17), cursor: Cursor())
        XCTAssertThrowsError(try PolynomialExpansionRequest.compile(rejected))
    }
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
