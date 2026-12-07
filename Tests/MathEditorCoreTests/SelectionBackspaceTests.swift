import XCTest
@testable import MathEditorCore

final class SelectionBackspaceTests: XCTestCase {
    func testDirectedNestedSelectionKeepsFocusAndRejectsInvalidEndpoints() {
        var editor = MathEditor()
        editor.replaceExpression([.fraction([.number("1"), .operatorSymbol("+"), .number("2")], [.number("9")])])
        let path = [CursorPath(atom: 0, slot: .numerator)]
        let anchor = Cursor(path: path, position: 3)
        let focus = Cursor(path: path, position: 1)
        XCTAssertTrue(editor.select(from: anchor, to: focus))
        XCTAssertEqual(editor.selection?.range, 1..<3)
        XCTAssertEqual(editor.cursor, focus)
        XCTAssertFalse(editor.select(from: anchor, to: Cursor(position: 0)))
        XCTAssertFalse(editor.select(from: anchor, to: Cursor(path: path, position: -1)))
        XCTAssertEqual(editor.selection?.range, 1..<3)
        XCTAssertTrue(editor.select(from: anchor, to: anchor))
        XCTAssertNil(editor.selection)
        XCTAssertEqual(editor.cursor, anchor)
    }
    func testSelectedRootRangeDeletesAsOneUndoableEdit() {
        var editor = MathEditor()
        let original: [FormulaNode] = [.variable("x"), .operatorSymbol("+"), .number("12"), .operatorSymbol("+"), .number("3")]
        editor.replaceExpression(original)
        XCTAssertTrue(editor.select(range: 0..<3))
        editor.input("backspace")
        XCTAssertEqual(editor.expression, [.operatorSymbol("+"), .number("3")])
        XCTAssertEqual(editor.cursor, Cursor(position: 0))
        editor.undo()
        XCTAssertEqual(editor.expression, original)
        XCTAssertEqual(editor.cursor, Cursor(position: 3))
        editor.redo()
        XCTAssertEqual(editor.expression, [.operatorSymbol("+"), .number("3")])
        XCTAssertEqual(editor.cursor, Cursor(position: 0))
    }

    func testNestedSelectionDeletesOnlyThatCell() {
        var editor = MathEditor()
        let numerator: [FormulaNode] = [.number("12"), .operatorSymbol("+"), .number("34")]
        let original: [FormulaNode] = [.fraction(numerator, [.number("9")]), .operatorSymbol("+"), .variable("x")]
        editor.replaceExpression(original)
        let path = [CursorPath(atom: 0, slot: .numerator)]
        XCTAssertTrue(editor.select(range: 0..<3, in: path))
        editor.input("backspace")
        XCTAssertEqual(editor.expression, [.fraction([], [.number("9")]), .operatorSymbol("+"), .variable("x")])
        XCTAssertEqual(editor.cursor, Cursor(path: path, position: 0))
        editor.undo()
        XCTAssertEqual(editor.expression, original)
        editor.redo()
        XCTAssertEqual(editor.expression, [.fraction([], [.number("9")]), .operatorSymbol("+"), .variable("x")])
    }

    func testSelectedStructureIsRemovedWholeAndInvalidSelectionDoesNotPersist() {
        var editor = MathEditor()
        let fraction = FormulaNode.fraction([.number("1")], [.number("2")])
        editor.replaceExpression([.number("3"), fraction, .number("45")])
        XCTAssertTrue(editor.select(range: 1..<2))
        editor.input("backspace")
        XCTAssertEqual(editor.expression, [.number("3"), .number("45")])
        XCTAssertEqual(editor.cursor, Cursor(position: 1))
        XCTAssertTrue(editor.select(range: 1..<2))
        XCTAssertFalse(editor.select(range: 0..<3))
        editor.input("backspace")
        XCTAssertEqual(editor.expression, [.number("3"), .number("4")])
    }
}
