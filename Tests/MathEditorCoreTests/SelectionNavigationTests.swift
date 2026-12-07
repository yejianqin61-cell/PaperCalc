import XCTest
@testable import MathEditorCore

final class SelectionNavigationTests: XCTestCase {
    func testTargetedInsertionUndoRedoAndInvalidTarget() {
        var editor = MathEditor()
        editor.replaceExpression([.number("2"), .operatorSymbol("+")])
        XCTAssertTrue(editor.moveCursor(to: Cursor(position: 0)))
        let before = editor.snapshot
        XCTAssertFalse(editor.insertOperand(.number("1"), at: Cursor(position: 99)))
        XCTAssertEqual(editor.snapshot, before)
        XCTAssertTrue(editor.insertOperand(.number("1"), at: Cursor(position: 2)))
        let after = editor.snapshot
        editor.undo()
        XCTAssertEqual(editor.snapshot, before)
        editor.redo()
        XCTAssertEqual(editor.snapshot, after)
    }
    func testArrowCollapsesEitherSelectionOrientationToRequestedBoundary() {
        let expression: [FormulaNode] = [.number("1"), .operatorSymbol("+"), .number("2")]
        for (anchor, focus) in [(1, 3), (3, 1)] {
            for (key, expected) in [("left", 1), ("right", 3)] {
                var editor = MathEditor()
                editor.replaceExpression(expression)
                XCTAssertTrue(editor.select(from: Cursor(position: anchor), to: Cursor(position: focus)))
                editor.input(key)
                XCTAssertEqual(editor.cursor, Cursor(position: expected))
                XCTAssertNil(editor.selection)
                XCTAssertEqual(editor.expression, expression)
            }
        }
    }

    func testNestedSelectionCollapsesWithinItsCell() {
        var editor = MathEditor()
        editor.replaceExpression([.fraction([.number("1"), .operatorSymbol("+"), .number("2")], [.number("3")])])
        let path = [CursorPath(atom: 0, slot: .numerator)]
        XCTAssertTrue(editor.select(from: Cursor(path: path, position: 3), to: Cursor(path: path, position: 0)))
        editor.input("left")
        XCTAssertEqual(editor.cursor, Cursor(path: path, position: 0))
        XCTAssertNil(editor.selection)
    }
}
