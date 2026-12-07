import XCTest
@testable import MathEditorCore

final class RationalPolynomialCancellationTests: XCTestCase {
    func testExactCancellationPreservesExcludedPoint() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let cube = FormulaNode.power([x], [.number("3")])
        let cases: [([FormulaNode], [FormulaNode], String, String)] = [
            ([square, .operatorSymbol("-"), .number("4")], [x, .operatorSymbol("-"), .number("2")], "x + 2", "2"),
            ([cube, .operatorSymbol("-"), .number("8")], [x, .operatorSymbol("-"), .number("2")], "x^2 + (2)×x + 4", "2"),
            ([.number("4"), square, .operatorSymbol("-"), .number("1")], [.number("2"), x, .operatorSymbol("-"), .number("1")], "(2)×x + 1", "1/2"),
            ([.number("2"), square, .operatorSymbol("+"), .number("4"), x], [.number("2"), x], "x + 2", "0"),
            ([x, .operatorSymbol("+"), .number("1")], [x, .operatorSymbol("+"), .number("1")], "1", "-1"),
            ([.number("0")], [x, .operatorSymbol("-"), .number("2")], "0", "2"),
            ([x, .operatorSymbol("-"), x], [.number("2"), x, .operatorSymbol("-"), .number("1")], "0", "1/2")
        ]
        for (top, bottom, result, excluded) in cases {
            for expression: [FormulaNode] in [[.fraction(top, bottom)], [.paren(top, close: .real), .operatorSymbol("/"), .paren(bottom, close: .ghost)]] {
                let actual = try RationalPolynomialCancellation.cancel(EditorSnapshot(expression: expression, cursor: Cursor()))
                XCTAssertEqual(actual.expression, result)
                XCTAssertEqual(actual.excludedValue, excluded)
                XCTAssertEqual(actual.display, "\(result)；x ≠ \(excluded)")
            }
        }
    }

    func testNonDivisibleAndUnsupportedDenominatorsFail() {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let cases: [FormulaNode] = [
            .fraction([square, .operatorSymbol("+"), .number("1")], [x, .operatorSymbol("-"), .number("1")]),
            .fraction([square], [square, .operatorSymbol("-"), .number("1")]),
            .fraction([.number("1")], [x]),
            .fraction([square], [.number("0")]),
            .fraction([.number("0")], [.number("0")]),
            .fraction([.number("0")], [square, .operatorSymbol("-"), .number("1")])
        ]
        for node in cases {
            XCTAssertThrowsError(try RationalPolynomialCancellation.cancel(EditorSnapshot(expression: [node], cursor: Cursor())))
        }
    }
}
