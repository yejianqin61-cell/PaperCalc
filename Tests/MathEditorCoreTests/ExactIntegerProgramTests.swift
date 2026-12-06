import XCTest
@testable import MathEditorCore

final class ExactIntegerProgramTests: XCTestCase {
    func testCompilesIntegerOperations() throws {
        var editor = MathEditor()
        for key in ["2", "1", "!", "+", "1"] { editor.input(key) }
        XCTAssertEqual(try ExactIntegerProgram.compile(editor.snapshot), "#21,F,#1,+")
    }

    func testCompilesCombinatoricsWithExistingPrecedence() throws {
        var editor = MathEditor()
        for key in ["2", "+", "1", "0", "0", "nCr", "5", "0", "*", "3"] { editor.input(key) }
        XCTAssertEqual(try ExactIntegerProgram.compile(editor.snapshot), "#2,#100,#50,K,#3,*,+")
    }

    func testCompilesModuloAtProductPrecedence() throws {
        var editor = MathEditor()
        for key in ["2", "+", "2", "1", "!", "mod", "7", "*", "3"] { editor.input(key) }
        XCTAssertEqual(try ExactIntegerProgram.compile(editor.snapshot), "#2,#21,F,#7,M,#3,*,+")
    }

    func testCompilesLargeIntegerAbsoluteValue() throws {
        var editor = MathEditor()
        for key in ["abs", "-", "2", "1", "!", "abs", "+", "1"] { editor.input(key) }
        XCTAssertEqual(try ExactIntegerProgram.compile(editor.snapshot), "#21,F,N,A,#1,+")
    }

    func testRejectsNonIntegerOperationsAndConstants() {
        for keys in [["pi", "+", "1"], ["sqrt", "2"], ["1", ".", "5", "+", "2"]] {
            var editor = MathEditor()
            for key in keys { editor.input(key) }
            XCTAssertThrowsError(try ExactIntegerProgram.compile(editor.snapshot))
        }
    }
}
