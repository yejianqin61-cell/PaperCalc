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

    func testCompilesFiniteDecimalsToExactRatios() throws {
        var editor = MathEditor()
        for key in ["2", "1", "!", "+", "1", ".", "2", "5"] { editor.input(key) }
        XCTAssertEqual(try ExactIntegerProgram.compile(editor.snapshot), "#21,F,#125,#100,/,+")
        var whole = MathEditor()
        for key in ["2", ".", "0", "0", "+", "1"] { whole.input(key) }
        XCTAssertEqual(try ExactIntegerProgram.compile(whole.snapshot), "#2,#1,+")
    }

    func testDecimalExpansionRespectsComplexityAndLongFractionLimits() throws {
        let digits = String(repeating: "0", count: 125) + "1"
        let snapshot = EditorSnapshot(expression: [.number("0." + digits)], cursor: Cursor())
        XCTAssertEqual(try ExactIntegerProgram.compile(snapshot), "#0" + digits + ",#1" + String(repeating: "0", count: 126) + ",/")
        var nodes: [FormulaNode] = []
        for index in 0..<170 {
            if index > 0 { nodes.append(.operatorSymbol("+")) }
            nodes.append(.number("0.5"))
        }
        XCTAssertThrowsError(try ExactIntegerProgram.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .outOfRange)
        }
    }

    func testRejectsInverseTrigonometryDespiteCollidingOpcode() throws {
        for name in ["asin", "acos", "atan"] {
            let snapshot = EditorSnapshot(expression: [.number("2"), .operatorSymbol("+"), .function(name, [.number("1")], close: .real)], cursor: Cursor())
            XCTAssertThrowsError(try ExactIntegerProgram.compile(snapshot), name)
        }
        let atan = EditorSnapshot(expression: [.function("atan", [.number("1")], close: .real)], cursor: Cursor())
        XCTAssertEqual(try ApproximateProgram.compile(atan, degrees: true), "#1,K")
        XCTAssertEqual(try ApproximateProgram.compile(atan, degrees: false), "#1,k")
    }

    func testRejectsNonIntegerOperationsAndConstants() {
        for keys in [["pi", "+", "1"], ["sqrt", "2"]] {
            var editor = MathEditor()
            for key in keys { editor.input(key) }
            XCTAssertThrowsError(try ExactIntegerProgram.compile(editor.snapshot))
        }
    }
}
