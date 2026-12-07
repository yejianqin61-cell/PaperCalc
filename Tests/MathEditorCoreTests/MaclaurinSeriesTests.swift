import XCTest
@testable import MathEditorCore

final class MaclaurinSeriesTests: XCTestCase {
    func testExponentialAndTrigonometricSeries() throws {
        let x = FormulaNode.variable("x")
        let exponential = EditorSnapshot(expression: [.power([.variable("e")], [x])], cursor: Cursor())
        XCTAssertEqual(try MaclaurinSeries.expand(exponential, order: 2), "1 + x + (1/2)×x^2 + O(x^3)")
        let sine = EditorSnapshot(expression: [.function("sin", [x], close: .ghost)], cursor: Cursor())
        XCTAssertEqual(try MaclaurinSeries.expand(sine, order: 5), "x - (1/6)×x^3 + (1/120)×x^5 + O(x^6)")
        let cosine = EditorSnapshot(expression: [.function("cos", [x], close: .real)], cursor: Cursor())
        XCTAssertEqual(try MaclaurinSeries.expand(cosine, order: 4), "1 - (1/2)×x^2 + (1/24)×x^4 + O(x^5)")
        XCTAssertThrowsError(try MaclaurinSeries.expand(sine, order: 5, degrees: true))
    }

    func testPolynomialTruncationAndBounds() throws {
        let x = FormulaNode.variable("x")
        let polynomial = EditorSnapshot(expression: [.number("2"), .operatorSymbol("-"), x, .operatorSymbol("+"), .power([x], [.number("3")])], cursor: Cursor())
        XCTAssertEqual(try MaclaurinSeries.expand(polynomial, order: 2), "2 - x + O(x^3)")
        XCTAssertEqual(try MaclaurinSeries.expand(polynomial, order: 0), "2 + O(x^1)")
        XCTAssertThrowsError(try MaclaurinSeries.expand(polynomial, order: 17))
        let unsupported = EditorSnapshot(expression: [.fraction([.number("1")], [x])], cursor: Cursor())
        XCTAssertThrowsError(try MaclaurinSeries.expand(unsupported, order: 2))
    }
}
