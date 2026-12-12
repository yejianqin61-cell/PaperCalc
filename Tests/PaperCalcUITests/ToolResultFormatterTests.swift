import XCTest
@testable import PaperCalcUI

final class ToolResultFormatterTests: XCTestCase {
    func testPlainFractionBecomesOneFormula() {
        XCTAssertEqual(
            ToolResultFormatter.content(for: "4/27"),
            .formulas([#"\frac{4}{27}"#], note: nil)
        )
    }

    func testSeveralAssignmentsBecomeSeveralLines() {
        XCTAssertEqual(
            ToolResultFormatter.content(for: "x = 1/3，y = 1/6"),
            .formulas([#"x=\frac{1}{3}"#, #"y=\frac{1}{6}"#], note: nil)
        )
    }

    func testVectorKeepsItsParentheses() {
        XCTAssertEqual(
            ToolResultFormatter.content(for: "(5, 7, 9)"),
            .formulas([#"\left(5,\;7,\;9\right)"#], note: nil)
        )
    }

    func testTwoBracketedFactorsAreNotReadAsAVector() {
        XCTAssertEqual(
            ToolResultFormatter.content(for: "(x - 1)(x + 1)"),
            .formulas([#"\left(x-1\right)\left(x+1\right)"#], note: nil)
        )
    }

    func testDomainConditionBecomesANote() {
        XCTAssertEqual(
            ToolResultFormatter.content(for: "x + 1；x ≠ 1"),
            .formulas(["x+1"], note: "x ≠ 1")
        )
    }

    func testMessagesStayAsText() {
        XCTAssertEqual(ToolResultFormatter.content(for: "无解"), .text("无解"))
    }

    func testOneUntypesettableLineKeepsTheWholeTextAsWritten() {
        XCTAssertEqual(ToolResultFormatter.content(for: "x = 1，y = 无解"), .text("x = 1，y = 无解"))
    }

    func testMatrixIsDrawnWithBrackets() {
        XCTAssertEqual(
            ToolResultFormatter.content(forMatrix: [["1", "2"], ["3", "4"]]),
            .formulas([#"\begin{bmatrix}1&2\\3&4\end{bmatrix}"#], note: nil)
        )
    }

    func testSingleValueMatrixDropsTheBrackets() {
        XCTAssertEqual(
            ToolResultFormatter.content(forMatrix: [["1/2"]]),
            .formulas([#"\frac{1}{2}"#], note: nil)
        )
    }

    func testMatrixWithAnUntypesettableCellFallsBackToRows() {
        XCTAssertEqual(
            ToolResultFormatter.content(forMatrix: [["1", "无"], ["3", "4"]]),
            .text("1    无\n3    4")
        )
    }

    func testMatrixIsReadRowByRow() {
        XCTAssertEqual(
            ToolResultFormatter.spokenMatrix([["1", "2"], ["3", "4"]]),
            "第 1 行：1，2；第 2 行：3，4"
        )
        XCTAssertEqual(ToolResultFormatter.spokenMatrix([["5"]]), "5")
    }
}
