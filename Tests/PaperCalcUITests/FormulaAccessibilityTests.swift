import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class FormulaAccessibilityTests: XCTestCase {
    func testEmptyAndNestedFormula() {
        XCTAssertEqual(FormulaAccessibility.description(of: []), "空公式")
        let formula: [FormulaNode] = [.fraction([.number("1")], [.power([.variable("x")], [.number("2")])]), .operatorSymbol("+"), .radical(index: nil, radicand: [])]
        XCTAssertEqual(FormulaAccessibility.description(of: formula), "分数，分子，1，分母，幂，底数，x，指数，2，幂结束，分数结束，加，平方根，被开方数，空公式，根式结束")
    }

    func testOpenDelimitersAndSpecializedStructuresAreDistinguishable() {
        XCTAssertEqual(FormulaAccessibility.description(of: [.paren([.variable("x")], close: .ghost)]), "左括号，x，括号未闭合")
        XCTAssertEqual(FormulaAccessibility.description(of: [.function("sin", [], close: .real)]), "函数 sin，参数，空公式，函数结束")
        XCTAssertEqual(FormulaAccessibility.description(of: [.log(base: nil, argument: [.number("2")])]), "自然对数，真数，2，对数结束")
        XCTAssertTrue(FormulaAccessibility.description(of: [.integral(lower: [], upper: [.number("1")], body: [.variable("x")], variable: "x")]).contains("下限，空公式，上限，1"))
    }

    func testCursorDescriptionIncludesNestedPathAndPosition() {
        XCTAssertEqual(FormulaAccessibility.cursorDescription(Cursor()), "光标位于主公式，第1个插入位置")
        let cursor = Cursor(path: [CursorPath(atom: 1, slot: .denominator), CursorPath(atom: 0, slot: .exponent)], position: 2)
        XCTAssertEqual(FormulaAccessibility.cursorDescription(cursor), "光标位于第2项的分母，第1项的指数，第3个插入位置")
    }

    func testCursorTraversalEntersCellsAndReversesIncludingEmptyCell() {
        let formula: [FormulaNode] = [.fraction([.number("1")], []), .variable("x")]
        let numerator = [CursorPath(atom: 0, slot: .numerator)]
        let denominator = [CursorPath(atom: 0, slot: .denominator)]
        let expected = [Cursor(position: 0), Cursor(path: numerator, position: 0), Cursor(path: numerator, position: 1), Cursor(path: denominator, position: 0), Cursor(position: 1), Cursor(position: 2)]
        for index in expected.indices {
            let snapshot = EditorSnapshot(expression: formula, cursor: expected[index])
            XCTAssertEqual(FormulaAccessibility.cursorStep(in: snapshot, delta: 1), expected[min(index + 1, expected.count - 1)])
            XCTAssertEqual(FormulaAccessibility.cursorStep(in: snapshot, delta: -1), expected[max(index - 1, 0)])
        }
        XCTAssertNil(FormulaAccessibility.cursorStep(in: EditorSnapshot(expression: formula, cursor: Cursor(position: 9)), delta: 1))
    }

    func testCursorTraversalVisitsNestedOptionalCells() {
        let expression: [FormulaNode] = [.radical(index: [.number("3")], radicand: [.power([.variable("x")], [])])]
        let index = Cursor(path: [CursorPath(atom: 0, slot: .index)], position: 0)
        let root = EditorSnapshot(expression: expression, cursor: Cursor())
        XCTAssertEqual(FormulaAccessibility.cursorStep(in: root, delta: 1), index)
        let indexEnd = EditorSnapshot(expression: expression, cursor: Cursor(path: index.path, position: 1))
        XCTAssertEqual(FormulaAccessibility.cursorStep(in: indexEnd, delta: 1), Cursor(path: [CursorPath(atom: 0, slot: .radicand)], position: 0))
    }

    func testCursorContextDescribesAdjacentNodesAndEmptyCells() {
        let expression: [FormulaNode] = [.fraction([.number("1"), .operatorSymbol("+"), .variable("x")], [])]
        let numerator = [CursorPath(atom: 0, slot: .numerator)]
        let denominator = [CursorPath(atom: 0, slot: .denominator)]
        XCTAssertEqual(FormulaAccessibility.cursorContext(in: EditorSnapshot(expression: expression, cursor: Cursor(path: numerator, position: 1))), "光标前，1，光标后，加")
        XCTAssertEqual(FormulaAccessibility.cursorContext(in: EditorSnapshot(expression: expression, cursor: Cursor(path: numerator, position: 0))), "光标前，单元格开头，光标后，1")
        XCTAssertEqual(FormulaAccessibility.cursorContext(in: EditorSnapshot(expression: expression, cursor: Cursor(path: numerator, position: 3))), "光标前，x，光标后，单元格末尾")
        XCTAssertEqual(FormulaAccessibility.cursorContext(in: EditorSnapshot(expression: expression, cursor: Cursor(path: denominator, position: 0))), "当前单元格为空")
        XCTAssertEqual(FormulaAccessibility.cursorContext(in: EditorSnapshot(expression: expression, cursor: Cursor(path: denominator, position: 1))), "光标位置不可用")
        XCTAssertEqual(FormulaAccessibility.cursorContext(in: EditorSnapshot(expression: expression, cursor: Cursor(path: [CursorPath(atom: 9, slot: .denominator)], position: 0))), "光标位置不可用")
    }

    func testSelectionDescriptionHandlesNestedAndStaleSnapshots() {
        var editor = MathEditor()
        editor.replaceExpression([.fraction([.number("1"), .operatorSymbol("+"), .variable("x")], [])])
        let path = [CursorPath(atom: 0, slot: .numerator)]
        XCTAssertTrue(editor.select(range: 1..<3, in: path))
        let selection = editor.selection
        XCTAssertEqual(FormulaAccessibility.selectionDescription(selection, in: editor.snapshot), "已选择2项，加，x")
        let stale = EditorSnapshot(expression: [], cursor: Cursor())
        XCTAssertEqual(FormulaAccessibility.selectionDescription(selection, in: stale), "选区不可用")
        XCTAssertTrue(editor.moveCursor(to: Cursor()))
        XCTAssertNil(FormulaAccessibility.selectionDescription(editor.selection, in: editor.snapshot))
    }
}
