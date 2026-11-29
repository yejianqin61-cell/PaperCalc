import XCTest
@testable import MathEditorCore

final class MathEditorCoreTests: XCTestCase {
    func testThreeFractionXPlusOneLeavesCursorAtDenominatorEnd() {
        var editor = MathEditor()
        ["3", "fraction", "x", "+", "1"].forEach { editor.input($0) }
        XCTAssertEqual(editor.expression, [.fraction([.number("3")], [.variable("x"), .operatorSymbol("+"), .number("1")])])
        XCTAssertEqual(editor.cursor, Cursor(path: [.denominator], position: 3))
    }

    func testFractionWithoutPrecedingTermHasEmptyNumeratorAndCursorThere() {
        var editor = MathEditor()
        editor.input("fraction")
        XCTAssertEqual(editor.expression, [.fraction([.empty], [.empty])])
        XCTAssertEqual(editor.cursor, Cursor(path: [.numerator], position: 0))
    }

    func testFunctionCreatesGhostCloseThenExplicitCloseConsumesIt() {
        var editor = MathEditor()
        editor.input("sin")
        XCTAssertEqual(editor.expression, [.function("sin", [.empty], ghostClose: true)])
        editor.input("x")
        editor.input(")")
        XCTAssertEqual(editor.expression, [.function("sin", [.variable("x")], ghostClose: false)])
        XCTAssertEqual(editor.cursor, Cursor(path: [], position: 1))
    }
}
