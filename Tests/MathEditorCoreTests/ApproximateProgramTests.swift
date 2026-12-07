import XCTest
@testable import MathEditorCore

final class ApproximateProgramTests: XCTestCase {
    func testApproximateOperandKeepsProvenance() throws {
        let snapshot = EditorSnapshot(expression: [.function("approx", [.number("1.23456789")], close: .real), .operatorSymbol("+"), .number("1")], cursor: Cursor())
        XCTAssertEqual(try ApproximateProgram.compile(snapshot), "#1.23456789,~,#1,+")
        XCTAssertThrowsError(try ExactIntegerProgram.compile(snapshot))
    }

    func testCompilesNestedPowerAndPrecedence() throws {
        var editor = MathEditor()
        for key in ["2", "pow", ".", "5", "right", "+", "3", "*", "4"] { editor.input(key) }
        XCTAssertEqual(try ApproximateProgram.compile(editor.snapshot), "#2,#.5,P,#3,#4,*,+")
    }

    func testCompilesCompoundLogarithms() throws {
        let expressions: [([FormulaNode], String)] = [
            ([.log(base: nil, argument: [.radical(index: nil, radicand: [.number("2")])]), .operatorSymbol("+"), .number("1")], "#2,S,L,#1,+"),
            ([.function("log", [.number("10")], close: .real), .operatorSymbol("+"), .number("1")], "#10,D,#1,+"),
            ([.log(base: [.number("2")], argument: [.number("8")]), .operatorSymbol("+"), .number("1")], "#2,#8,B,#1,+")
        ]
        for (nodes, expected) in expressions {
            XCTAssertEqual(try ApproximateProgram.compile(EditorSnapshot(expression: nodes, cursor: Cursor())), expected)
        }
    }

    func testCompilesHyperbolicIndependentlyOfAngleMode() throws {
        let nodes: [FormulaNode] = [.function("asinh", [.number("1")], close: .real), .operatorSymbol("+"), .number("1")]
        let snapshot = EditorSnapshot(expression: nodes, cursor: Cursor())
        XCTAssertEqual(try ApproximateProgram.compile(snapshot, degrees: true), "#1,h,#1,+")
        XCTAssertEqual(try ApproximateProgram.compile(snapshot, degrees: false), "#1,h,#1,+")
    }

    func testCompilesInverseTrigonometry() throws {
        let nodes: [FormulaNode] = [.function("asin", [.number(".5")], close: .real), .operatorSymbol("+"), .number("1")]
        let snapshot = EditorSnapshot(expression: nodes, cursor: Cursor())
        XCTAssertEqual(try ApproximateProgram.compile(snapshot, degrees: true), "#.5,I,#1,+")
        XCTAssertEqual(try ApproximateProgram.compile(snapshot, degrees: false), "#.5,i,#1,+")
    }

    func testCompilesTrigonometryForAngleMode() throws {
        let nested = EditorSnapshot(expression: [.radical(index: nil, radicand: [.function("sin", [.number("1")], close: .real)])], cursor: Cursor())
        XCTAssertEqual(try ApproximateProgram.compile(nested, degrees: true), "#1,u,S")
        XCTAssertEqual(try ApproximateProgram.compile(nested, degrees: false), "#1,s,S")
        let nodes: [FormulaNode] = [.function("sin", [.number("30")], close: .real), .operatorSymbol("+"), .number("1")]
        let snapshot = EditorSnapshot(expression: nodes, cursor: Cursor())
        XCTAssertEqual(try ApproximateProgram.compile(snapshot, degrees: true), "#30,u,#1,+")
        XCTAssertEqual(try ApproximateProgram.compile(snapshot, degrees: false), "#30,s,#1,+")
    }

    func testCompilesConstantsAndImplicitMultiplication() throws {
        var editor = MathEditor()
        for key in ["2", "pi", "+", "e"] { editor.input(key) }
        XCTAssertEqual(try ApproximateProgram.compile(editor.snapshot), "#2,p,*,E,+")
        var unknown = MathEditor()
        unknown.input("x")
        XCTAssertThrowsError(try ApproximateProgram.compile(unknown.snapshot))
    }

    func testCompilesCompoundNthRootsAndExactRoots() throws {
        let structured: [FormulaNode] = [.radical(index: [.number("1"), .operatorSymbol("+"), .number("2")], radicand: [.number("2")]), .operatorSymbol("+"), .number("1")]
        XCTAssertEqual(try ApproximateProgram.compile(EditorSnapshot(expression: structured, cursor: Cursor())), "#1,#2,+,#2,R,#1,+")
        let irrational: [FormulaNode] = [.radical(index: [.number("3")], radicand: [.number("2")]), .operatorSymbol("+"), .number("1")]
        XCTAssertEqual(try ApproximateProgram.compile(EditorSnapshot(expression: irrational, cursor: Cursor())), "#3,#2,R,#1,+")
        let exact: [FormulaNode] = [.radical(index: [.number("3")], radicand: [.operatorSymbol("-"), .number("8")]), .operatorSymbol("+"), .radical(index: nil, radicand: [.number("2")])]
        XCTAssertEqual(try ApproximateProgram.compile(EditorSnapshot(expression: exact, cursor: Cursor())), "#2,N,#2,S,+")
    }

    func testCompilesPostfixPercentageAndFactorial() throws {
        var editor = MathEditor()
        for key in ["sqrt", "2", "right", "+", "5", "!"] { editor.input(key) }
        XCTAssertEqual(try ApproximateProgram.compile(editor.snapshot), "#2,S,#5,F,+")
        var percent = MathEditor()
        for key in ["sqrt", "2", "right", "*", "5", "0", "%"] { percent.input(key) }
        XCTAssertEqual(try ApproximateProgram.compile(percent.snapshot), "#2,S,#50,#100,/,*")
        percent.input("%")
        XCTAssertEqual(try ApproximateProgram.compile(percent.snapshot), "#2,S,#50,#100,/,#100,/,*")
        var negative = MathEditor()
        for key in ["-", "3", "!", "+", "sqrt", "2"] { negative.input(key) }
        XCTAssertEqual(try ApproximateProgram.compile(negative.snapshot), "#3,F,N,#2,S,+")
    }

    func testCompilesPrecedenceAndStructuredRoots() throws {
        var editor = MathEditor()
        for key in ["sqrt", "2", "right", "+", "3", "*", "4"] { editor.input(key) }
        XCTAssertEqual(try ApproximateProgram.compile(editor.snapshot), "#2,S,#3,#4,*,+")
    }

    func testCompilesImplicitMultiplicationAndRejectsPostfix() throws {
        var editor = MathEditor()
        for key in ["2", "sqrt", "3", "right", "-", "1"] { editor.input(key) }
        XCTAssertEqual(try ApproximateProgram.compile(editor.snapshot), "#2,#3,S,*,#1,-")
        editor.input("mod")
        editor.input("2")
        XCTAssertThrowsError(try ApproximateProgram.compile(editor.snapshot))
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
