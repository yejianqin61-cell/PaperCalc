import XCTest
@testable import MathEditorCore

final class MaclaurinSeriesTests: XCTestCase {
    func testCancelledHighDegreeTermsInLinearArguments() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let argument: [FormulaNode] = [square, .operatorSymbol("-"), square, .operatorSymbol("+"), x]
        let sine = EditorSnapshot(expression: [.function("sin", argument, close: .real)], cursor: Cursor())
        let simpleSine = EditorSnapshot(expression: [.function("sin", [x], close: .real)], cursor: Cursor())
        let exponential = EditorSnapshot(expression: [.power([.variable("e")], argument)], cursor: Cursor())
        let simpleExponential = EditorSnapshot(expression: [.power([.variable("e")], [x])], cursor: Cursor())
        for degrees in [false, true] {
            XCTAssertEqual(try MaclaurinSeries.expand(sine, order: 3, degrees: degrees), try MaclaurinSeries.expand(simpleSine, order: 3, degrees: degrees))
            XCTAssertEqual(try MaclaurinSeries.expand(exponential, order: 3, degrees: degrees), try MaclaurinSeries.expand(simpleExponential, order: 3, degrees: degrees))
        }
    }
    func testDegreeTrigonometricQuadrantOffsets() throws {
        let x = FormulaNode.variable("x")
        func function(_ name: String, _ offset: Int) -> EditorSnapshot {
            let argument: [FormulaNode] = [x, .operatorSymbol(offset < 0 ? "-" : "+"), .number(String(abs(offset)))]
            return EditorSnapshot(expression: [.function(name, argument, close: .real)], cursor: Cursor())
        }
        XCTAssertEqual(try MaclaurinSeries.expand(function("sin", 90), order: 2, degrees: true), "1 - ((π/180)^2/2)×x^2 + O(x^3)")
        XCTAssertEqual(try MaclaurinSeries.expand(function("sin", -90), order: 2, degrees: true), "-1 + ((π/180)^2/2)×x^2 + O(x^3)")
        XCTAssertEqual(try MaclaurinSeries.expand(function("cos", 90), order: 3, degrees: true), "-(π/180)×x + ((π/180)^3/6)×x^3 + O(x^4)")
        XCTAssertEqual(try MaclaurinSeries.expand(function("cos", 180), order: 2, degrees: true), "-1 + ((π/180)^2/2)×x^2 + O(x^3)")
        XCTAssertThrowsError(try MaclaurinSeries.expand(function("sin", 90), order: 2, degrees: false))
        XCTAssertThrowsError(try MaclaurinSeries.expand(function("cos", 30), order: 2, degrees: true))
    }
    func testTrigonometricRationalLinearArguments() throws {
        let x = FormulaNode.variable("x")
        func function(_ name: String, _ argument: [FormulaNode]) -> EditorSnapshot {
            EditorSnapshot(expression: [.function(name, argument, close: .ghost)], cursor: Cursor())
        }
        let sine = function("sin", [.number("2"), x])
        XCTAssertEqual(try MaclaurinSeries.expand(sine, order: 3), "(2)×x - (4/3)×x^3 + O(x^4)")
        XCTAssertEqual(try MaclaurinSeries.expand(sine, order: 3, degrees: true), "(2×π/180)×x - (4/3×(π/180)^3)×x^3 + O(x^4)")
        let cosine = function("cos", [.operatorSymbol("-"), .number("2"), x])
        XCTAssertEqual(try MaclaurinSeries.expand(cosine, order: 2), "1 - (2)×x^2 + O(x^3)")
        let fractional = function("sin", [.operatorSymbol("-"), .fraction([x], [.number("2")])])
        XCTAssertEqual(try MaclaurinSeries.expand(fractional, order: 3), "-(1/2)×x + (1/48)×x^3 + O(x^4)")
        XCTAssertEqual(try MaclaurinSeries.expand(function("sin", [.number("0")]), order: 3), "0 + O(x^4)")
        XCTAssertThrowsError(try MaclaurinSeries.expand(function("sin", [x, .operatorSymbol("+"), .number("1")]), order: 3))
        XCTAssertThrowsError(try MaclaurinSeries.expand(function("cos", [.power([x], [.number("2")])]), order: 3))
    }
    func testExponentialOfRationalLinearArgument() throws {
        let x = FormulaNode.variable("x")
        func exponential(_ argument: [FormulaNode]) -> EditorSnapshot {
            EditorSnapshot(expression: [.power([.variable("e")], argument)], cursor: Cursor())
        }
        XCTAssertEqual(try MaclaurinSeries.expand(exponential([.number("2"), x]), order: 3), "1 + (2)×x + (2)×x^2 + (4/3)×x^3 + O(x^4)")
        XCTAssertEqual(try MaclaurinSeries.expand(exponential([.operatorSymbol("-"), x]), order: 2), "1 - x + (1/2)×x^2 + O(x^3)")
        XCTAssertEqual(try MaclaurinSeries.expand(exponential([.fraction([x], [.number("2")])]), order: 2), "1 + (1/2)×x + (1/8)×x^2 + O(x^3)")
        XCTAssertEqual(try MaclaurinSeries.expand(exponential([.number("0")]), order: 2), "1 + O(x^3)")
        XCTAssertEqual(try MaclaurinSeries.expand(exponential([x, .operatorSymbol("+"), .number("1")]), order: 2), "e^(1) + (e^(1))×x + (1/2×e^(1))×x^2 + O(x^3)")
        let shifted: [FormulaNode] = [.operatorSymbol("-"), x, .operatorSymbol("-"), .fraction([.number("1")], [.number("2")])]
        XCTAssertEqual(try MaclaurinSeries.expand(exponential(shifted), order: 2), "e^(-1/2) - (e^(-1/2))×x + (1/2×e^(-1/2))×x^2 + O(x^3)")
        XCTAssertEqual(try MaclaurinSeries.expand(exponential([.number("1")]), order: 2), "e^(1) + O(x^3)")
        XCTAssertThrowsError(try MaclaurinSeries.expand(exponential([.power([x], [.number("2")])]), order: 2))
    }
    func testExponentialAndTrigonometricSeries() throws {
        let x = FormulaNode.variable("x")
        let exponential = EditorSnapshot(expression: [.power([.variable("e")], [x])], cursor: Cursor())
        XCTAssertEqual(try MaclaurinSeries.expand(exponential, order: 2), "1 + x + (1/2)×x^2 + O(x^3)")
        let sine = EditorSnapshot(expression: [.function("sin", [x], close: .ghost)], cursor: Cursor())
        XCTAssertEqual(try MaclaurinSeries.expand(sine, order: 5), "x - (1/6)×x^3 + (1/120)×x^5 + O(x^6)")
        let cosine = EditorSnapshot(expression: [.function("cos", [x], close: .real)], cursor: Cursor())
        XCTAssertEqual(try MaclaurinSeries.expand(cosine, order: 4), "1 - (1/2)×x^2 + (1/24)×x^4 + O(x^5)")
        XCTAssertEqual(try MaclaurinSeries.expand(sine, order: 3, degrees: true), "(π/180)×x - ((π/180)^3/6)×x^3 + O(x^4)")
        XCTAssertEqual(try MaclaurinSeries.expand(cosine, order: 2, degrees: true), "1 - ((π/180)^2/2)×x^2 + O(x^3)")
        XCTAssertTrue(try MaclaurinSeries.expand(exponential, order: 16).contains("(1/20922789888000)×x^16"))
        XCTAssertTrue(try MaclaurinSeries.expand(sine, order: 16).contains("- (1/1307674368000)×x^15"))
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
