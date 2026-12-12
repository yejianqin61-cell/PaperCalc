import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class EditorHeightTests: XCTestCase {
    func testEmptyFormulaIsOneRow() {
        XCTAssertEqual(rows([]), 1)
    }

    func testTwoFractionsSideBySideAreTwoRows() {
        XCTAssertEqual(rows([.fraction([.number("1")], [.number("3")]), .operatorSymbol("+"),
                             .fraction([.number("1")], [.number("6")])]), 2)
    }

    func testFractionInTheNumeratorIsThreeRows() {
        XCTAssertEqual(rows([.fraction([half], [.number("3")])]), 3)
    }

    func testFractionUnderARootIsTwoRows() {
        XCTAssertEqual(rows([.radical(index: nil, radicand: [half])]), 2)
    }

    func testIntegralIsThreeRows() {
        XCTAssertEqual(rows([.integral(lower: [.number("0")], upper: [.number("1")], body: [.variable("x")], variable: "x")]), 3)
    }

    func testOneRowHeight() {
        XCTAssertEqual(height(1, 800), 96, accuracy: 0.001)
    }

    func testTwoRowHeight() {
        XCTAssertEqual(height(2, 800), 136, accuracy: 0.001)
    }

    func testHeightStopsGrowingAtFourRows() {
        XCTAssertEqual(height(9, 800), 216, accuracy: 0.001)
    }

    func testHeightIsAtMostThirtyPercentOfTheSpace() {
        XCTAssertEqual(height(4, 500), 150, accuracy: 0.001)
    }

    func testHeightNeverDropsBelowOneRow() {
        XCTAssertEqual(height(1, 100), 96, accuracy: 0.001)
    }

    func testPlainContentStaysOnOneRow() {
        XCTAssertEqual(rows([.number("123"), .operatorSymbol("+"), .number("456")]), 1)
        XCTAssertEqual(rows(Array(repeating: .number("1"), count: 1000)), 1)
        XCTAssertEqual(rows([.paren(one, close: .real), .abs(one, close: .real),
                             .function("sin", one, close: .real), .radical(index: nil, radicand: one)]), 1)
    }

    func testEmptySlotsStillTakeARow() {
        XCTAssertEqual(rows([.fraction([], [])]), 2)
        XCTAssertEqual(rows([.fraction(one, [])]), 2)
        XCTAssertEqual(rows([.fraction([], one)]), 2)
    }

    func testFractionRowsAddUpFromTopAndBottom() {
        XCTAssertEqual(rows([.fraction([.variable("x"), .operatorSymbol("+"), .number("1")], one)]), 2)
        XCTAssertEqual(rows([.fraction(one, [half])]), 3)
        XCTAssertEqual(rows([.fraction([half], [half])]), 4)
        XCTAssertEqual(rows([.fraction([.fraction([half], one)], one)]), 4)
    }

    func testTheTallestNeighbourWins() {
        let tall = FormulaNode.fraction([half], one)
        XCTAssertEqual(rows([half, .operatorSymbol("+"), tall, .number("5")]), 3)
        XCTAssertEqual(rows([tall, .operatorSymbol("+"), half]), 3)
        XCTAssertEqual(rows([.fraction([.number("2"), half, .number("3")], one)]), 3)
    }

    func testWrappersDoNotAddRows() {
        XCTAssertEqual(rows([.paren([half], close: .real)]), 2)
        XCTAssertEqual(rows([.abs([half], close: .ghost)]), 2)
        XCTAssertEqual(rows([.function("sin", [half], close: .ghost)]), 2)
        XCTAssertEqual(rows([.radical(index: [.number("3")], radicand: [half])]), 2)
        XCTAssertEqual(rows([.radical(index: nil, radicand: [.fraction([half], one)])]), 3)
        XCTAssertEqual(rows([.paren([.abs([.radical(index: nil, radicand: [half])], close: .real)], close: .real)]), 2)
    }

    func testSumNeedsThreeRows() {
        XCTAssertEqual(rows([.sum(lower: one, upper: one, body: one)]), 3)
        XCTAssertGreaterThanOrEqual(rows([.sum(lower: [], upper: [], body: [])]), 3)
        XCTAssertGreaterThanOrEqual(rows([.integral(lower: [], upper: [], body: [], variable: "x")]), 3)
    }

    func testDerivativeNeedsTwoRows() {
        XCTAssertEqual(rows([.derivative(variable: "x", body: [.variable("x")])]), 2)
        XCTAssertGreaterThanOrEqual(rows([.derivative(variable: "x", body: [])]), 2)
        XCTAssertGreaterThanOrEqual(rows([.derivative(variable: "x", body: [.fraction([half], one)])]), 2)
    }

    func testTallConstructsAddUpInsideAFraction() {
        let integral = FormulaNode.integral(lower: one, upper: one, body: one, variable: "x")
        let derivative = FormulaNode.derivative(variable: "x", body: one)
        XCTAssertGreaterThanOrEqual(rows([.fraction([integral], one)]), 4)
        XCTAssertGreaterThanOrEqual(rows([.fraction([derivative], [derivative])]), 4)
        XCTAssertGreaterThanOrEqual(rows([half, integral]), 3)
    }

    func testPowersAndLogarithmsNeverHideTallContent() {
        XCTAssertGreaterThanOrEqual(rows([.power([half], one)]), 2)
        XCTAssertGreaterThanOrEqual(rows([.power([.variable("x")], [half])]), 2)
        XCTAssertGreaterThanOrEqual(rows([.log(base: one, argument: [half])]), 2)
        XCTAssertLessThanOrEqual(rows([.power([.variable("x")], [.number("2")])]), 2)
    }

    func testDeepNestingDoesNotCrash() {
        var nodes = one
        for _ in 0..<200 { nodes = [.fraction(nodes, one)] }
        XCTAssertGreaterThanOrEqual(rows(nodes), 4)
        XCTAssertEqual(height(rows(nodes), 800), 216, accuracy: 0.001)
    }

    func testEachRowUpToFourMakesTheEditorTaller() {
        XCTAssertLessThan(height(1, 800), height(2, 800))
        XCTAssertLessThan(height(2, 800), height(3, 800))
        XCTAssertLessThan(height(3, 800), height(4, 800))
        XCTAssertEqual(height(4, 800), 216, accuracy: 0.001)
        XCTAssertEqual(height(5, 800), 216, accuracy: 0.001)
    }

    func testRowCountsBelowOneCountAsOne() {
        for count in [0, -1, -100, Int.min] {
            XCTAssertEqual(height(count, 800), 96, accuracy: 0.001, "rows \(count)")
        }
    }

    func testHugeRowCountDoesNotOverflow() {
        XCTAssertEqual(height(Int.max, 800), 216, accuracy: 0.001)
    }

    func testThirtyPercentLimitAroundItsThresholds() {
        XCTAssertEqual(height(4, 720), 216, accuracy: 0.001)
        XCTAssertEqual(height(4, 700), 210, accuracy: 0.001)
        XCTAssertEqual(height(2, 400), 120, accuracy: 0.001)
        XCTAssertEqual(height(1, 400), 96, accuracy: 0.001)
        XCTAssertEqual(height(2, 300), 96, accuracy: 0.001)
        XCTAssertEqual(height(4, 10_000), 216, accuracy: 0.001)
    }

    func testUnusableSpaceStillGivesASensibleHeight() {
        XCTAssertEqual(height(4, 0), 96, accuracy: 0.001)
        XCTAssertEqual(height(4, -500), 96, accuracy: 0.001)
        for space in [Double.nan, Double.infinity, -Double.infinity, Double.greatestFiniteMagnitude] {
            let value = height(4, space)
            XCTAssertTrue(value.isFinite && value >= 96 && value <= 216, "space \(space) gave \(value)")
        }
    }

    func testHeightIsMonotonicAndBounded() {
        for count in 0...6 {
            var previous = 0.0
            for space in stride(from: 0.0, through: 1200.0, by: 25.0) {
                let value = height(count, space)
                XCTAssertGreaterThanOrEqual(value, 95.999, "rows \(count) space \(space)")
                XCTAssertLessThanOrEqual(value, min(216, max(96, space * 0.3)) + 0.001, "rows \(count) space \(space)")
                XCTAssertGreaterThanOrEqual(value, previous - 0.001, "rows \(count) space \(space)")
                XCTAssertGreaterThanOrEqual(height(count + 1, space), value - 0.001, "rows \(count) space \(space)")
                previous = value
            }
        }
    }

    private var one: [FormulaNode] { [.number("1")] }

    private var half: FormulaNode { .fraction([.number("1")], [.number("2")]) }

    private func rows(_ nodes: [FormulaNode]) -> Int {
        CalculatorLayout.formulaRows(nodes)
    }

    private func height(_ rows: Int, _ space: Double) -> Double {
        CalculatorLayout.editorHeight(rows: rows, availableHeight: space)
    }
}
