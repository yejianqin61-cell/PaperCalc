import XCTest
@testable import MathEditorCore

final class QuadraticFactorizationTests: XCTestCase {
    func testExactFactorizationAndBounds() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        func factor(_ nodes: [FormulaNode]) throws -> String {
            try QuadraticFactorization.factor(EditorSnapshot(expression: nodes, cursor: Cursor()))
        }
        XCTAssertEqual(try factor([square, .operatorSymbol("-"), .number("1")]), "(x - 1)×((1)×x + (1))")
        XCTAssertEqual(try factor([.number("2"), square, .operatorSymbol("+"), .number("5"), x, .operatorSymbol("+"), .number("2")]), "(x + 2)×((2)×x + (1))")
        XCTAssertEqual(try factor([square, .operatorSymbol("-"), .number("32"), x, .operatorSymbol("+"), .number("256")]), "(x - 16)×((1)×x + (-16))")
        XCTAssertEqual(try factor([square]), "(x)×((1)×x + (0))")
        XCTAssertEqual(try factor([.number("6"), square, .operatorSymbol("-"), .number("5"), x, .operatorSymbol("+"), .number("1")]), "(x - (1/2))×((6)×x + (-2))")
        XCTAssertEqual(try factor([.number("6"), square, .operatorSymbol("+"), .number("5"), x, .operatorSymbol("+"), .number("1")]), "(x + (1/2))×((6)×x + (2))")
        XCTAssertEqual(try factor([.number("64"), square, .operatorSymbol("-"), .number("16"), x, .operatorSymbol("+"), .number("1")]), "(x - (1/8))×((64)×x + (-8))")
        XCTAssertThrowsError(try factor([.number("81"), square, .operatorSymbol("-"), .number("18"), x, .operatorSymbol("+"), .number("1")]))
        XCTAssertThrowsError(try factor([square, .operatorSymbol("+"), .number("1")]))
        XCTAssertThrowsError(try factor([square, .operatorSymbol("-"), .number("34"), x, .operatorSymbol("+"), .number("289")]))
        XCTAssertThrowsError(try factor([x, .operatorSymbol("+"), .number("1")]))
        XCTAssertThrowsError(try factor([.fraction([square], [x])]))
    }
}
