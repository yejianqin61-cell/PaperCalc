import XCTest
@testable import MathEditorCore

final class NumericBackspaceTests: XCTestCase {
    func testBackspaceDeletesOneNumericCharacterAndKeepsCursor() {
        var editor = MathEditor()
        for key in ["1", "2", ".", "3"] { editor.input(key) }
        XCTAssertEqual(editor.expression, [.number("12.3")])
        editor.input("backspace")
        XCTAssertEqual(editor.expression, [.number("12.")])
        XCTAssertEqual(editor.cursor, Cursor(position: 1))
        editor.input("backspace")
        XCTAssertEqual(editor.expression, [.number("12")])
        editor.input("backspace")
        XCTAssertEqual(editor.expression, [.number("1")])
        editor.input("backspace")
        XCTAssertEqual(editor.expression, [])
        XCTAssertEqual(editor.cursor, Cursor(position: 0))
    }

    func testNestedBackspaceAndUndoPreserveFraction() {
        var editor = MathEditor()
        for key in ["3", "fraction", "1", "2", "backspace"] { editor.input(key) }
        XCTAssertEqual(editor.expression, [.fraction([.number("3")], [.number("1")])])
        XCTAssertEqual(editor.cursor, Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 1))
        editor.undo()
        XCTAssertEqual(editor.expression, [.fraction([.number("3")], [.number("12")])])
        editor.redo()
        XCTAssertEqual(editor.expression, [.fraction([.number("3")], [.number("1")])])
        editor.input("backspace")
        XCTAssertEqual(editor.expression, [.fraction([.number("3")], [])])
        editor.input("backspace")
        XCTAssertEqual(editor.expression, [.number("3")])
    }
}
