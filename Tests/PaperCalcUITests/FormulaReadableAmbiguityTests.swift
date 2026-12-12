import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class FormulaReadableAmbiguityTests: XCTestCase {
    private func typed(_ keys: [String]) -> [FormulaNode] {
        var editor = MathEditor()
        for key in keys { editor.input(key) }
        return editor.snapshot.expression
    }

    private func assertReadDifferently(_ first: [FormulaNode], _ second: [FormulaNode],
                                       file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertNotEqual(first, second, "the two inputs must be different formulas", file: file, line: line)
        XCTAssertNotEqual(FormulaReadableText.text(for: first), FormulaReadableText.text(for: second),
                          file: file, line: line)
    }

    func testNaturalLogIsNotReadAsCommonLog() {
        assertReadDifferently(typed(["ln", "8"]), typed(["log", "8"]))
    }

    func testRootOfTwoTimesThreeIsNotReadAsRootOfTwentyThree() {
        assertReadDifferently(typed(["sqrt", "2", "right", "3"]), typed(["sqrt", "2", "3"]))
    }

    func testOneThirdTimesTwoIsNotReadAsOneOverThirtyTwo() {
        assertReadDifferently(typed(["fraction", "1", "right", "3", "right", "2"]),
                              typed(["fraction", "1", "right", "3", "2"]))
    }

    func testSquareTimesThreeIsNotReadAsPowerTwentyThree() {
        assertReadDifferently(typed(["x", "pow", "2", "right", "3"]), typed(["x", "pow", "2", "3"]))
    }

    func testThreeTimesSquareRootIsNotReadAsCubeRoot() {
        let radicand: [FormulaNode] = [.variable("x"), .operatorSymbol("+"), .number("1")]
        assertReadDifferently(typed(["3", "sqrt", "x", "+", "1"]),
                              [.radical(index: [.number("3")], radicand: radicand)])
    }
}
