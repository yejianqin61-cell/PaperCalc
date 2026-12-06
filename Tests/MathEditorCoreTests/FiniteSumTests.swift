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

    func testEmptyIntervalsDoNotOverflowWhileMeasuringLength() throws {
        let largest: [FormulaNode] = [.variable("k"), .operatorSymbol("="), .number("9223372036854775807")]
        let smallest: [FormulaNode] = [.operatorSymbol("-"), .number("9223372036854775807")]
        XCTAssertEqual(try sum(largest, smallest, [.variable("k")]), "0")
        XCTAssertThrowsError(try sum(largest, smallest, [.variable("y")]))
        let ascending: [FormulaNode] = [.variable("k"), .operatorSymbol("="), .operatorSymbol("-"), .number("9223372036854775807")]
        XCTAssertThrowsError(try sum(ascending, [.number("9223372036854775807")], [.variable("k")]))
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
