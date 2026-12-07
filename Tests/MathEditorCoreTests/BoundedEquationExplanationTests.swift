import XCTest
@testable import MathEditorCore

final class BoundedEquationExplanationTests: XCTestCase {
    private func equation(_ left: FormulaNode, _ right: FormulaNode) -> EditorSnapshot {
        EditorSnapshot(expression: [left, .operatorSymbol("="), right], cursor: Cursor())
    }
    func testRulesRequireMatchingVerifiedResult() throws {
        let x = FormulaNode.variable("x")
        let cases: [(EditorSnapshot, String, String)] = [
            (equation(.fraction([x, .operatorSymbol("-"), .number("1")], [x, .operatorSymbol("-"), .number("2")]), .number("0")), "x = 1", "分母"),
            (equation(.radical(index: nil, radicand: [x]), .number("2")), "x = 4", "平方"),
            (equation(.abs([x], close: .real), .number("3")), "x = -3, 3", "绝对值"),
            (equation(.power([.number("2")], [x]), .number("8")), "x = 3", "底数"),
            (equation(.power([.variable("e")], [x]), .power([.variable("e")], [.number("2")])), "x = 2", "同底")
        ]
        for (snapshot, result, keyword) in cases {
            let steps = try XCTUnwrap(BoundedEquationExplanation.steps(for: snapshot, result: result))
            XCTAssertTrue(steps.joined().contains(keyword))
            XCTAssertEqual(steps.last, "结论：\(result)。")
            XCTAssertNil(BoundedEquationExplanation.steps(for: snapshot, result: "x = 999"))
        }
    }
    func testNoSolutionDoesNotSuggestInvalidSquaring() throws {
        let root = FormulaNode.radical(index: nil, radicand: [.variable("x")])
        let snapshot = EditorSnapshot(expression: [root, .operatorSymbol("="), .operatorSymbol("-"), .number("2")], cursor: Cursor())
        let steps = try XCTUnwrap(BoundedEquationExplanation.steps(for: snapshot, result: "无实数解"))
        XCTAssertTrue(steps.joined().contains("不能等于负数"))
        XCTAssertFalse(steps.joined().contains("两侧平方"))
    }
}
