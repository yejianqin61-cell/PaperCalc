import XCTest
@testable import MathEditorCore

final class ApproximateProgramTests: XCTestCase {
    func testCompilesPrecedenceAndStructuredRoots() throws {
        var editor = MathEditor()
        for key in ["sqrt", "2", "right", "+", "3", "*", "4"] { editor.input(key) }
        XCTAssertEqual(try ApproximateProgram.compile(editor.snapshot), "#2,S,#3,#4,*,+")
    }

    func testRejectsUnsupportedAndIncompleteExpressions() {
        var editor = MathEditor()
        editor.input("sin")
        XCTAssertThrowsError(try ApproximateProgram.compile(editor.snapshot))
        var incomplete = MathEditor()
        for key in ["sqrt", "2", "right", "+"] { incomplete.input(key) }
        XCTAssertThrowsError(try ApproximateProgram.compile(incomplete.snapshot))
    }
}
