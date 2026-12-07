import XCTest
@testable import MathEditorCore

final class PolynomialFactorizationTests: XCTestCase {
    func testHigherDegreeFactorizationAndBounds() throws {
        let x = FormulaNode.variable("x")
        func power(_ n: Int) -> FormulaNode { .power([x], [.number(String(n))]) }
        func factor(_ nodes: [FormulaNode]) throws -> String {
            try PolynomialFactorization.factor(EditorSnapshot(expression: nodes, cursor: Cursor()))
        }
        XCTAssertEqual(try factor([power(3), .operatorSymbol("-"), .number("1")]), "(x - 1)×((1)×x^2 + (1)×x + (1))")
        XCTAssertEqual(try factor([power(3)]), "(x)×((1)×x^2 + (0))")
        let cancelled: [FormulaNode] = [power(3), .operatorSymbol("-"), power(3), .operatorSymbol("+"), power(2), .operatorSymbol("-"), .number("1")]
        XCTAssertEqual(try factor(cancelled), "(x - 1)×((1)×x + (1))")
        XCTAssertEqual(try QuadraticFactorization.factor(EditorSnapshot(expression: cancelled, cursor: Cursor())), "(x - 1)×((1)×x + (1))")
        XCTAssertThrowsError(try factor([power(3), .operatorSymbol("-"), power(3), .operatorSymbol("+"), x]))
        XCTAssertThrowsError(try factor([power(3), .operatorSymbol("-"), power(3)]))
        XCTAssertEqual(try factor([.number("2"), power(3), .operatorSymbol("-"), power(2), .operatorSymbol("+"), .number("2"), x, .operatorSymbol("-"), .number("1")]), "(x - (1/2))×((2)×x^2 + (2))")
        XCTAssertThrowsError(try factor([power(3), .operatorSymbol("-"), .number("2")]))
        XCTAssertThrowsError(try factor([power(17), .operatorSymbol("-"), .number("1")]))
        XCTAssertThrowsError(try factor([x, .operatorSymbol("+"), .number("1")]))
    }
}
