import XCTest
@testable import MathEditorCore

final class SelectionReplacementTests: XCTestCase {
    func testOrdinaryInputReplacesSelectionAndIsOneUndoableEdit() {
        var editor = MathEditor()
        let original: [FormulaNode] = [.number("1"), .operatorSymbol("+"), .number("2")]
        editor.replaceExpression(original)
        XCTAssertTrue(editor.select(from: Cursor(position: 3), to: Cursor(position: 1)))
        editor.input("7")
        XCTAssertEqual(editor.expression, [.number("17")])
        XCTAssertNil(editor.selection)
        editor.undo()
        XCTAssertEqual(editor.expression, original)
        editor.redo()
        XCTAssertEqual(editor.expression, [.number("17")])
    }

    func testNestedStructuredOperandReplacesSelectedAtoms() {
        var editor = MathEditor()
        editor.replaceExpression([.fraction([.number("1"), .operatorSymbol("+"), .number("2")], [.number("3")])])
        let path = [CursorPath(atom: 0, slot: .numerator)]
        XCTAssertTrue(editor.select(range: 0..<3, in: path))
        editor.insertOperand(.variable("x"))
        XCTAssertEqual(editor.expression, [.fraction([.variable("x")], [.number("3")])])
        editor.undo()
        XCTAssertEqual(editor.expression, [.fraction([.number("1"), .operatorSymbol("+"), .number("2")], [.number("3")])])
    }

    func testDuplicateDecimalDoesNotDeleteSelection() {
        var editor = MathEditor()
        editor.replaceExpression([.number("1.2"), .operatorSymbol("+"), .number("3")])
        XCTAssertTrue(editor.select(range: 1..<3))
        editor.input(".")
        XCTAssertEqual(editor.expression, [.number("1.2"), .operatorSymbol("+"), .number("3")])
        XCTAssertEqual(editor.selection?.range, 1..<3)
    }
}
