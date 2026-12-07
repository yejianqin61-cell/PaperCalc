import XCTest
@testable import MathEditorCore

final class CursorHistoryTests: XCTestCase {
    func testArrowMovementDoesNotCreateUndoStep() {
        var editor = MathEditor()
        editor.input("1")
        editor.input("+")
        editor.input("left")
        editor.undo()
        XCTAssertEqual(editor.expression, [.number("1")])
        editor.redo()
        XCTAssertEqual(editor.expression, [.number("1"), .operatorSymbol("+")])
    }

    func testArrowMovementPreservesRedo() {
        var editor = MathEditor()
        for key in ["1", "+", "2"] { editor.input(key) }
        editor.undo()
        editor.input("left")
        editor.redo()
        XCTAssertEqual(editor.expression, [.number("1"), .operatorSymbol("+"), .number("2")])
    }

    func testCollapsingSelectionDoesNotConsumeUndo() {
        var editor = MathEditor()
        for key in ["1", "+", "2"] { editor.input(key) }
        XCTAssertTrue(editor.select(range: 0..<3))
        editor.input("left")
        XCTAssertNil(editor.selection)
        editor.undo()
        XCTAssertEqual(editor.expression, [.number("1"), .operatorSymbol("+")])
    }
}
