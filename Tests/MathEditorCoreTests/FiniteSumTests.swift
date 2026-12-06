import XCTest
@testable import MathEditorCore

final class FiniteSumTests: XCTestCase {
    private func sum(_ lower: [FormulaNode], _ upper: [FormulaNode], _ body: [FormulaNode]) throws -> String {
        try FiniteSum.evaluate(EditorSnapshot(expression: [.sum(lower: lower, upper: upper, body: body)], cursor: Cursor()))
    }

    func testExactPolynomialAndRationalSums() throws {
        let lower: [FormulaNode] = [.variable("k"), .operatorSymbol("="), .number("1")]
        XCTAssertEqual(try sum(lower, [.number("10")], [.variable("k")]), "55")
        XCTAssertEqual(try sum(lower, [.number("3")], [.power([.variable("k")], [.number("2")])]), "14")
        XCTAssertEqual(try sum(lower, [.number("3")], [.fraction([.number("1")], [.variable("k")])]), "11/6")
        XCTAssertEqual(try sum([.variable("x"), .operatorSymbol("="), .operatorSymbol("-"), .number("2")], [.number("2")], [.variable("x")]), "0")
        XCTAssertEqual(try sum(lower, [.number("0")], [.variable("k")]), "0")
    }

    func testExactRadicalTermsAndEmptyInterval() throws {
        let lower: [FormulaNode] = [.variable("k"), .operatorSymbol("="), .number("1")]
        let square: FormulaNode = .power([.variable("k")], [.number("2")])
        XCTAssertEqual(try sum(lower, [.number("3")], [.radical(index: nil, radicand: [square])]), "6")
        let cube: FormulaNode = .power([.variable("k")], [.number("3")])
        XCTAssertEqual(try sum(lower, [.number("3")], [.radical(index: [.number("3")], radicand: [cube])]), "6")
        XCTAssertEqual(try sum(lower, [.number("2")], [.radical(index: [.variable("k")], radicand: [square])]), "3")
        let fromZero: [FormulaNode] = [.variable("k"), .operatorSymbol("="), .number("0")]
        XCTAssertThrowsError(try sum(fromZero, [.number("2")], [.radical(index: [.variable("k")], radicand: [.number("1")])]))
        XCTAssertEqual(try sum(lower, [.number("1")], [.radical(index: [.number("3")], radicand: [.operatorSymbol("-"), .number("8")])]), "-2")
        XCTAssertThrowsError(try sum(lower, [.number("2")], [.radical(index: nil, radicand: [.variable("k")])]))
        let empty: [FormulaNode] = [.variable("k"), .operatorSymbol("="), .number("2")]
        XCTAssertEqual(try sum(empty, [.number("1")], [.radical(index: nil, radicand: [.operatorSymbol("-"), .variable("k")])]), "0")
        XCTAssertThrowsError(try sum(empty, [.number("1")], [.radical(index: nil, radicand: [])]))
        XCTAssertThrowsError(try sum(empty, [.number("1")], [.radical(index: [], radicand: [.number("1")])]))
    }
    func testExactPiMultipleSums() throws {
        let lower: [FormulaNode] = [.variable("k"), .operatorSymbol("="), .number("1")]
        XCTAssertEqual(try sum(lower, [.number("3")], [.variable("k"), .variable("pi")]), "6π")
        XCTAssertEqual(try sum(lower, [.number("3")], [.fraction([.variable("π")], [.number("2")])]), "3π/2")
        let fromNegative: [FormulaNode] = [.variable("k"), .operatorSymbol("="), .operatorSymbol("-"), .number("1")]
        XCTAssertEqual(try sum(fromNegative, [.number("1")], [.variable("k"), .variable("pi")]), "0")
        XCTAssertThrowsError(try sum(lower, [.number("3")], [.variable("k"), .operatorSymbol("+"), .variable("pi")]))
    }
    func testConstantTermAcrossMaximumRange() throws {
        let lower: [FormulaNode] = [.variable("k"), .operatorSymbol("="), .number("1")]
        XCTAssertEqual(try sum(lower, [.number("10000")], [.fraction([.number("1")], [.number("4")])]), "2500")
        XCTAssertEqual(try sum(lower, [.number("10000")], [.fraction([.variable("pi")], [.number("4")])]), "2500π")
        XCTAssertThrowsError(try sum(lower, [.number("10000")], [.fraction([.number("1")], [.number("0")])]))
        XCTAssertEqual(try sum(lower, [.number("3")], [.variable("k")]), "6")
    }

    func testEmptyIntervalsDoNotOverflowWhileMeasuringLength() throws {
        let largest: [FormulaNode] = [.variable("k"), .operatorSymbol("="), .number("9223372036854775807")]
        let smallest: [FormulaNode] = [.operatorSymbol("-"), .number("9223372036854775807")]
        XCTAssertEqual(try sum(largest, smallest, [.variable("k")]), "0")
        XCTAssertThrowsError(try sum(largest, smallest, [.variable("y")]))
        let ascending: [FormulaNode] = [.variable("k"), .operatorSymbol("="), .operatorSymbol("-"), .number("9223372036854775807")]
        XCTAssertThrowsError(try sum(ascending, [.number("9223372036854775807")], [.variable("k")]))
    }

    func testEmptySumRejectsIncompleteBodyWithoutEvaluatingTerms() throws {
        let lower: [FormulaNode] = [.variable("k"), .operatorSymbol("="), .number("0")]
        let upper: [FormulaNode] = [.operatorSymbol("-"), .number("1")]
        for body: [FormulaNode] in [
            [.variable("k"), .operatorSymbol("+")],
            [.fraction([.number("1")], [])],
            [.paren([.variable("k"), .operatorSymbol("*")], close: .real)]
        ] {
            XCTAssertThrowsError(try sum(lower, upper, body))
        }
        XCTAssertEqual(try sum(lower, upper, [.fraction([.number("1")], [.variable("k")])]), "0")
    }

    func testEmptySumValidatesNumberSyntax() throws {
        let lower: [FormulaNode] = [.variable("k"), .operatorSymbol("="), .number("2")]
        for text in ["1.2.3", "12x", "-3", ".", ""] {
            XCTAssertThrowsError(try sum(lower, [.number("1")], [.number(text)]), text)
            XCTAssertThrowsError(try sum(lower, [.number("1")], [.fraction([.number("1")], [.number(text)])]), text)
        }
        for text in ["0", ".5", "1.", "12.34"] {
            XCTAssertEqual(try sum(lower, [.number("1")], [.number(text)]), "0")
        }
    }

    func testEmptySumRejectsUnsupportedOperators() throws {
        let lower: [FormulaNode] = [.variable("k"), .operatorSymbol("="), .number("2")]
        for symbol in ["=", "^", "unknown"] {
            XCTAssertThrowsError(try sum(lower, [.number("1")], [.variable("k"), .operatorSymbol(symbol), .number("2")]))
        }
        for symbol in ["+", "-", "*", "/", "mod", "nPr", "nCr"] {
            XCTAssertEqual(try sum(lower, [.number("1")], [.variable("k"), .operatorSymbol(symbol), .number("2")]), "0")
        }
        for symbol in ["%", "!"] {
            XCTAssertEqual(try sum(lower, [.number("1")], [.variable("k"), .operatorSymbol(symbol)]), "0")
        }
    }

    func testRejectsInvalidBoundsTermsAndExcessiveRange() {
        let lower: [FormulaNode] = [.variable("k"), .operatorSymbol("="), .number("1")]
        XCTAssertThrowsError(try sum(lower, [.number("1.5")], [.variable("k")]))
        XCTAssertThrowsError(try sum(lower, [.number("10001")], [.variable("k")]))
        XCTAssertThrowsError(try sum(lower, [.number("2")], [.fraction([.number("1")], [.variable("k"), .operatorSymbol("-"), .number("1")])]))
        XCTAssertThrowsError(try sum(lower, [.number("2")], [.variable("y")]))
        XCTAssertThrowsError(try sum(lower, [.number("2")], []))
    }
}
