import XCTest
@testable import MathEditorCore

final class PolynomialAntiderivativeTests: XCTestCase {
    func testExactPolynomialAntiderivatives() throws {
        let x = FormulaNode.variable("x")
        func integrate(_ nodes: [FormulaNode]) throws -> String {
            try PolynomialAntiderivative.integrate(EditorSnapshot(expression: nodes, cursor: Cursor()))
        }
        XCTAssertEqual(try integrate([.number("0")]), "0 + C")
        XCTAssertEqual(try integrate([.number("1")]), "x + C")
        XCTAssertEqual(try integrate([.power([x], [.number("2")])]), "(1/3)×x^3 + C")
        XCTAssertEqual(try integrate([.number("3"), .power([x], [.number("2")]), .operatorSymbol("-"), .number("2"), x, .operatorSymbol("+"), .number("1")]), "x - x^2 + x^3 + C")
        XCTAssertEqual(try integrate([.power([x], [.number("16")])]), "(1/17)×x^17 + C")
        XCTAssertThrowsError(try integrate([.fraction([.number("1")], [x])]))
        XCTAssertThrowsError(try integrate([.fraction([x], [.number("0")])]))
    }
}
