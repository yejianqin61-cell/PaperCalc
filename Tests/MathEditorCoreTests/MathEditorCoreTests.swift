import XCTest
@testable import MathEditorCore

final class MathEditorCoreTests: XCTestCase {
    func testThreeFractionXPlusOneLeavesCursorAtDenominatorEnd() {
        var editor = MathEditor()
        ["3", "fraction", "x", "+", "1"].forEach { editor.input($0) }
        XCTAssertEqual(editor.expression, [.fraction([.number("3")], [.variable("x"), .operatorSymbol("+"), .number("1")])])
        XCTAssertEqual(editor.cursor, Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 3))
    }

    func testFractionWithoutPrecedingTermHasEmptyNumeratorAndCursorThere() {
        var editor = MathEditor()
        editor.input("fraction")
        XCTAssertEqual(editor.expression, [.fraction([], [])])
        XCTAssertEqual(editor.cursor, Cursor(path: [CursorPath(atom: 0, slot: .numerator)], position: 0))
    }

    func testConsecutiveDigitsAndDecimalFormOneNumberToken() {
        var editor = MathEditor()
        ["1", "2", ".", "5", "fraction"].forEach { editor.input($0) }
        XCTAssertEqual(editor.expression, [.fraction([.number("12.5")], [])])
        XCTAssertEqual(editor.cursor, Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 0))
    }

    func testFunctionCreatesGhostCloseThenExplicitCloseConsumesIt() {
        var editor = MathEditor()
        editor.input("sin")
        XCTAssertEqual(editor.expression, [.function("sin", [], close: .ghost)])
        editor.input("x")
        editor.input(")")
        XCTAssertEqual(editor.expression, [.function("sin", [.variable("x")], close: .real)])
        XCTAssertEqual(editor.cursor, Cursor(path: [], position: 1))
    }
}
