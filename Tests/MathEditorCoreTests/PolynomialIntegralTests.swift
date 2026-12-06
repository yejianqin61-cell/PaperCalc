import XCTest
@testable import MathEditorCore

final class PolynomialIntegralTests: XCTestCase {
    private func integral(_ lower: [FormulaNode], _ upper: [FormulaNode], _ body: [FormulaNode]) throws -> String {
        try PolynomialIntegral.evaluate(EditorSnapshot(expression: [.integral(lower: lower, upper: upper, body: body, variable: "x")], cursor: Cursor()))
    }

    func testPolynomialIntegrals() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        XCTAssertEqual(try integral([.number("0")], [.number("1")], [square]), "1/3")
        XCTAssertEqual(try integral([.number("1")], [.number("0")], [square]), "-1/3")
        XCTAssertEqual(try integral([.number("0")], [.number("2")], [.paren([x, .operatorSymbol("+"), .number("1")], close: .real), x]), "14/3")
        XCTAssertEqual(try integral([.operatorSymbol("-"), .number("1")], [.number("1")], [x]), "0")
        XCTAssertEqual(try integral([.number("0")], [.number("1")], [.fraction([x], [.number("2")])]), "1/4")
        XCTAssertEqual(try integral([.number("2")], [.number("2")], [x]), "0")
    }

    func testRejectsNonpolynomialAndInvalidExpressions() {
        let x = FormulaNode.variable("x")
        for body: [FormulaNode] in [[.fraction([.number("1")], [x])], [.function("sin", [x], close: .real)], [.power([x], [.number("17")])], [.variable("y")], []] {
            XCTAssertThrowsError(try integral([.number("0")], [.number("1")], body), "\(body)")
        }
        XCTAssertThrowsError(try integral([.number("0")], [.number("1")], [.fraction([x], [.number("0")])]))
    }
}
