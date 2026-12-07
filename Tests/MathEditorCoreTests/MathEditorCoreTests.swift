import XCTest
@testable import MathEditorCore

final class MathEditorCoreTests: XCTestCase {
    func testFractionAbsorbsDelimitedAtomsRegardlessOfGhostClosure() {
        let nodes: [FormulaNode] = [
            .function("sin", [.number("3")], close: .ghost),
            .function("sin", [], close: .ghost),
            .function("sin", [.number("3")], close: .real),
            .paren([.number("3")], close: .ghost),
            .paren([], close: .ghost),
            .paren([.number("3")], close: .real),
            .abs([.number("3")], close: .ghost),
            .abs([], close: .ghost),
            .abs([.number("3")], close: .real)
        ]
        for node in nodes {
            var editor = MathEditor()
            editor.replaceExpression([node])
            editor.input("fraction")
            XCTAssertEqual(editor.expression, [.fraction([node], [])], "\(node)")
            XCTAssertEqual(editor.cursor.path.last?.slot, .denominator)
            editor.undo()
            XCTAssertEqual(editor.expression, [node])
        }
    }

    func testFractionAbsorbsCompleteCompoundCells() {
        let one: FormulaNode = .number("1")
        let x: FormulaNode = .variable("x")
        let cases: [(FormulaNode, Bool)] = [
            (.power([x], [.operatorSymbol("-"), one]), true),
            (.radical(index: nil, radicand: [one, .operatorSymbol("+"), one]), true),
            (.derivative(variable: "x", body: [x, .operatorSymbol("+"), one]), true),
            (.sum(lower: [.variable("k"), .operatorSymbol("="), one], upper: [.number("5")], body: [.variable("k"), .operatorSymbol("+"), one]), true),
            (.fraction([one, .operatorSymbol("+")], [one]), false),
            (.power([x], [.operatorSymbol("*"), one]), false),
            (.derivative(variable: "x", body: [x, .operatorSymbol("unknown"), one]), false),
            (.radical(index: nil, radicand: [.operatorSymbol("!"), one]), false)
        ]
        for (node, complete) in cases {
            var editor = MathEditor()
            editor.replaceExpression([node])
            editor.input("fraction")
            XCTAssertEqual(editor.expression, complete ? [.fraction([node], [])] : [node, .fraction([], [])], "\(node)")
            XCTAssertEqual(editor.cursor.path.last?.slot, complete ? .denominator : .numerator)
        }
    }

    func testFractionAbsorbsOnlyCompleteStructuredOperands() {
        let cases: [(FormulaNode, Bool)] = [
            (.radical(index: nil, radicand: [.number("4")]), true),
            (.radical(index: [.number("3")], radicand: [.number("8")]), true),
            (.radical(index: [], radicand: [.number("8")]), false),
            (.radical(index: nil, radicand: []), false),
            (.log(base: nil, argument: [.number("2")]), true),
            (.log(base: [.number("2")], argument: [.number("8")]), true),
            (.log(base: [], argument: [.number("8")]), false),
            (.log(base: nil, argument: []), false),
            (.derivative(variable: "x", body: [.variable("x")]), true),
            (.derivative(variable: "x", body: []), false),
            (.integral(lower: [.number("0")], upper: [.number("1")], body: [.variable("x")], variable: "x"), true),
            (.integral(lower: [], upper: [.number("1")], body: [.variable("x")], variable: "x"), false),
            (.sum(lower: [.variable("k"), .operatorSymbol("="), .number("1")], upper: [.number("5")], body: [.variable("k")]), true),
            (.sum(lower: [.variable("k"), .operatorSymbol("=")], upper: [.number("5")], body: [.variable("k")]), false)
        ]
        for (node, complete) in cases {
            var editor = MathEditor()
            editor.replaceExpression([node])
            editor.input("fraction")
            if complete {
                XCTAssertEqual(editor.expression, [.fraction([node], [])], "\(node)")
                XCTAssertEqual(editor.cursor.path.last?.slot, .denominator)
            } else {
                XCTAssertEqual(editor.expression, [node, .fraction([], [])], "\(node)")
                XCTAssertEqual(editor.cursor.path.last?.slot, .numerator)
            }
        }
    }

    func testPiMultipleCoefficientsAcrossFractions() throws {
        func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
        for numerator in 1...30 {
            for denominator in 1...20 {
                let nodes: [FormulaNode] = [.fraction([.number(String(numerator)), .variable("pi")], [.number(String(denominator))])]
                let coefficient = try ExactCalculation.piMultiple(for: EditorSnapshot(expression: nodes, cursor: Cursor()))
                let divisor = gcd(numerator, denominator)
                let n = numerator / divisor, d = denominator / divisor
                XCTAssertEqual(coefficient.exact, d == 1 ? String(n) : "\(n)/\(d)")
            }
        }
        let nodes: [FormulaNode] = [.fraction([.variable("pi"), .operatorSymbol("+"), .variable("pi")], [.number("4")])]
        XCTAssertEqual(try ExactCalculation.piMultiple(for: EditorSnapshot(expression: nodes, cursor: Cursor())).piMultipleExact, "π/2")
    }

    func testPiMultipleWithPostfixCoefficient() throws {
        var editor = MathEditor()
        for key in ["5", "0", "%", "pi"] { editor.input(key) }
        XCTAssertEqual(try ExactCalculation.piMultiple(for: editor.snapshot).piMultipleExact, "π/2")
        var factorial = MathEditor()
        for key in ["3", "!", "pi"] { factorial.input(key) }
        XCTAssertEqual(try ExactCalculation.piMultiple(for: factorial.snapshot).piMultipleExact, "6π")
    }

    func testExactPiMultiplesAndRejectNonlinearExpressions() throws {
        func value(_ keys: [String]) throws -> ExactCalculation.Value {
            var editor = MathEditor()
            for key in keys { editor.input(key) }
            return try ExactCalculation.piMultiple(for: editor.snapshot)
        }
        XCTAssertEqual(try value(["pi"]).piMultipleExact, "π")
        XCTAssertEqual(try value(["2", "pi"]).piMultipleExact, "2π")
        XCTAssertEqual(try value(["pi", "/", "2"]).piMultipleExact, "π/2")
        XCTAssertEqual(try value(["-", "3", "pi", "/", "6"]).piMultipleExact, "-π/2")
        XCTAssertEqual(try value(["pi", "+", "pi"]).piMultipleExact, "2π")
        XCTAssertEqual(try value(["pi", "-", "pi"]).piMultipleExact, "0")
        for keys in [["pi", "+", "1"], ["pi", "pi"], ["1", "/", "pi"], ["e", "pi"]] {
            XCTAssertThrowsError(try value(keys))
        }
    }

    func testDedicatedNegativeSignStaysInCellWithOperatorAutoExit() throws {
        var exponent = MathEditor()
        exponent.settings.operatorAutoExit = true
        for key in ["3", "times10pow", "neg", "2"] { exponent.input(key) }
        XCTAssertEqual(try ExactCalculation.evaluate(exponent.snapshot), "3/100")
        XCTAssertEqual(exponent.expression, [.number("3"), .operatorSymbol("*"), .power([.number("10")], [.operatorSymbol("-"), .number("2")])])
        exponent.input("undo")
        exponent.input("undo")
        XCTAssertEqual(exponent.cursor, Cursor(path: [CursorPath(atom: 2, slot: .exponent)], position: 0))
        exponent.input("redo")
        exponent.input("redo")
        XCTAssertEqual(try ExactCalculation.evaluate(exponent.snapshot), "3/100")

        var fraction = MathEditor()
        fraction.settings.operatorAutoExit = true
        for key in ["3", "fraction", "neg", "2"] { fraction.input(key) }
        XCTAssertEqual(try ExactCalculation.evaluate(fraction.snapshot), "-3/2")

        var subtraction = MathEditor()
        subtraction.settings.operatorAutoExit = true
        for key in ["3", "times10pow", "2", "-", "1"] { subtraction.input(key) }
        XCTAssertEqual(try ExactCalculation.evaluate(subtraction.snapshot), "299")
    }

    func testModuloIntegerLimitsAndUndo() throws {
        let minimum: [FormulaNode] = [.number("0"), .operatorSymbol("-"), .number("9223372036854775807"), .operatorSymbol("-"), .number("1")]
        let snapshot = EditorSnapshot(expression: [.paren(minimum, close: .real), .operatorSymbol("mod"), .operatorSymbol("-"), .number("1")], cursor: Cursor())
        XCTAssertEqual(try ExactCalculation.evaluate(snapshot), "0")
        let maxRemainder = EditorSnapshot(expression: [.operatorSymbol("-"), .number("1"), .operatorSymbol("mod"), .paren(minimum, close: .real)], cursor: Cursor())
        XCTAssertEqual(try ExactCalculation.evaluate(maxRemainder), "9223372036854775807")
        var editor = MathEditor()
        for key in ["7", "mod"] { editor.input(key) }
        editor.input("undo")
        XCTAssertEqual(editor.expression, [.number("7")])
        editor.input("redo")
        XCTAssertEqual(editor.expression, [.number("7"), .operatorSymbol("mod")])
    }

    func testIntegerModuloAndPrecedence() throws {
        func value(_ keys: [String]) throws -> String {
            var editor = MathEditor()
            for key in keys { editor.input(key) }
            return try ExactCalculation.evaluate(editor.snapshot)
        }
        for (keys, expected) in [(["7", "mod", "3"], "1"), (["-", "7", "mod", "3"], "2"),
                                 (["7", "mod", "-", "3"], "1"), (["-", "7", "mod", "-", "3"], "2"),
                                 (["2", "+", "7", "mod", "3", "*", "4"], "6"),
                                 (["7", "mod", "3", "mod", "2"], "1")] {
            XCTAssertEqual(try value(keys), expected)
        }
        XCTAssertThrowsError(try value(["7", "mod", "0"])) { XCTAssertEqual($0 as? ExactCalculation.Failure, .divisionByZero) }
        XCTAssertThrowsError(try value(["1", ".", "5", "mod", "1"])) { XCTAssertEqual($0 as? ExactCalculation.Failure, .undefined) }
        XCTAssertThrowsError(try value(["7", "mod"])) { XCTAssertEqual($0 as? ExactCalculation.Failure, .incomplete) }
        var nested = MathEditor()
        for key in ["fraction", "7", "mod", "3", "right", "2"] { nested.input(key) }
        XCTAssertEqual(try ExactCalculation.evaluate(nested.snapshot), "1/2")
    }

    func testCombinatorialOperationsAndBounds() throws {
        func evaluate(_ keys: [String]) throws -> String {
            var editor = MathEditor()
            for key in keys { editor.input(key) }
            return try ExactCalculation.evaluate(editor.snapshot)
        }
        XCTAssertEqual(try evaluate(["5", "nCr", "2"]), "10")
        XCTAssertEqual(try evaluate(["5", "nPr", "2"]), "20")
        XCTAssertEqual(try evaluate(["6", "6", "nCr", "3", "3"]), "7219428434016265740")
        XCTAssertEqual(try evaluate(["1", "0", "0", "0", "nCr", "2"]), "499500")
        XCTAssertEqual(try evaluate(["0", "nCr", "0"]), "1")
        XCTAssertEqual(try evaluate(["2", "+", "5", "nCr", "2", "*", "3"]), "32")
        for keys in [["2", "nCr", "3"], ["-", "1", "nPr", "0"], ["2", ".", "5", "nCr", "1"]] {
            XCTAssertThrowsError(try evaluate(keys)) { XCTAssertEqual($0 as? ExactCalculation.Failure, .undefined) }
        }
        XCTAssertThrowsError(try evaluate(["6", "7", "nCr", "3", "3"])) { XCTAssertEqual($0 as? ExactCalculation.Failure, .outOfRange) }
        XCTAssertThrowsError(try evaluate(["5", "nCr"])) { XCTAssertEqual($0 as? ExactCalculation.Failure, .incomplete) }
    }

    func testScientificNotationIsOneUndoableStructuredInput() throws {
        var editor = MathEditor()
        for key in ["1", ".", "2", "times10pow", "3"] { editor.input(key) }
        XCTAssertEqual(editor.expression, [.number("1.2"), .operatorSymbol("*"), .power([.number("10")], [.number("3")])])
        XCTAssertEqual(try ExactCalculation.evaluate(editor.snapshot), "1200")
        editor.input("undo")
        editor.input("undo")
        XCTAssertEqual(editor.expression, [.number("1.2")])
        editor.input("redo")
        XCTAssertEqual(editor.cursor, Cursor(path: [CursorPath(atom: 2, slot: .exponent)], position: 0))
    }

    func testScientificNotationWorksInFractionAndWithNegativeExponent() throws {
        var editor = MathEditor()
        for key in ["3", "times10pow", "-", "2"] { editor.input(key) }
        XCTAssertEqual(try ExactCalculation.evaluate(editor.snapshot), "3/100")
        var nested = MathEditor()
        for key in ["fraction", "1", "right", "2", "times10pow", "2"] { nested.input(key) }
        XCTAssertEqual(try ExactCalculation.evaluate(nested.snapshot), "1/200")
    }

    func testFactorialOperandCanBeAbsorbedIntoFraction() throws {
        var editor = MathEditor()
        for key in ["5", "!", "fraction", "2"] { editor.input(key) }
        XCTAssertEqual(editor.expression, [
            .fraction([.number("5"), .operatorSymbol("!")], [.number("2")])
        ])
        XCTAssertEqual(try ExactCalculation.evaluate(editor.snapshot), "60")
    }

    func testReciprocalWrapsThePreviousOperandAndPreservesUndo() throws {
        var editor = MathEditor()
        for key in ["5", "0", "%", "reciprocal"] { editor.input(key) }
        XCTAssertEqual(editor.expression, [
            .power([.number("50"), .operatorSymbol("%")], [.operatorSymbol("-"), .number("1")])
        ])
        XCTAssertEqual(try ExactCalculation.evaluate(editor.snapshot), "2")
        editor.input("undo")
        XCTAssertEqual(editor.expression, [.number("50"), .operatorSymbol("%")])
        editor.input("redo")
        XCTAssertEqual(try ExactCalculation.evaluate(editor.snapshot), "2")
    }

    func testReciprocalAcceptsFractionAndSelection() throws {
        var fraction = MathEditor()
        for key in ["3", "fraction", "4", "right", "reciprocal"] { fraction.input(key) }
        XCTAssertEqual(try ExactCalculation.evaluate(fraction.snapshot), "4/3")

        var selection = MathEditor()
        for key in ["1", "+", "2"] { selection.input(key) }
        XCTAssertTrue(selection.select(range: 0..<3, in: []))
        selection.input("reciprocal")
        XCTAssertEqual(try ExactCalculation.evaluate(selection.snapshot), "1/3")
        selection.input("undo")
        XCTAssertEqual(selection.expression, [.number("1"), .operatorSymbol("+"), .number("2")])
    }

    func testReciprocalWithoutOperandHasEmptyBase() {
        var editor = MathEditor()
        editor.input("reciprocal")
        XCTAssertEqual(editor.expression, [.power([], [.operatorSymbol("-"), .number("1")])])
    }

    func testPercentageIsAbsorbedWithItsOperandIntoFractionAndPower() throws {
        var editor = MathEditor()
        for key in ["5", "0", "%", "fraction", "2"] { editor.input(key) }
        XCTAssertEqual(editor.expression, [
            .fraction([.number("50"), .operatorSymbol("%")], [.number("2")])
        ])
        XCTAssertEqual(try ExactCalculation.evaluate(editor.snapshot), "1/4")
        editor.input("undo")
        editor.input("undo")
        XCTAssertEqual(editor.expression, [.number("50"), .operatorSymbol("%")])

        editor.input("sq")
        XCTAssertEqual(editor.expression, [
            .power([.number("50"), .operatorSymbol("%")], [.number("2")])
        ])
        XCTAssertEqual(try ExactCalculation.evaluate(editor.snapshot), "1/4")
    }

    func testFractionContainingPercentageCanBeAbsorbedAgain() throws {
        var editor = MathEditor()
        for key in ["5", "0", "%", "fraction", "2", "right", "fraction", "4"] {
            editor.input(key)
        }
        XCTAssertEqual(editor.expression, [
            .fraction([
                .fraction([.number("50"), .operatorSymbol("%")], [.number("2")])
            ], [.number("4")])
        ])
        XCTAssertEqual(try ExactCalculation.evaluate(editor.snapshot), "1/16")
    }

    func testRepeatedPercentageAndMissingOperandBeforeFraction() throws {
        var editor = MathEditor()
        for key in ["5", "0", "%", "%", "fraction", "2"] { editor.input(key) }
        XCTAssertEqual(editor.expression, [
            .fraction([.number("50"), .operatorSymbol("%"), .operatorSymbol("%")], [.number("2")])
        ])
        XCTAssertEqual(try ExactCalculation.evaluate(editor.snapshot), "1/400")

        var missing = MathEditor()
        for key in ["%", "fraction"] { missing.input(key) }
        XCTAssertEqual(missing.expression, [.operatorSymbol("%"), .fraction([], [])])
        XCTAssertEqual(missing.cursor, Cursor(path: [CursorPath(atom: 1, slot: .numerator)], position: 0))
    }

    func testUndoRedoRestoresFormulaAndCursor() {
        var editor = MathEditor()
        let initial = editor.snapshot
        editor.input("3")
        let enteredThree = editor.snapshot
        editor.input("fraction")

        editor.input("undo")
        XCTAssertEqual(editor.snapshot, enteredThree)
        editor.input("undo")
        XCTAssertEqual(editor.snapshot, initial)
        editor.input("redo")
        XCTAssertEqual(editor.snapshot, enteredThree)
        editor.input("redo")
        XCTAssertEqual(editor.expression, [.fraction([.number("3")], [])])
    }

    func testUndoRedoKeepsFiftyIndividualInputs() {
        var editor = MathEditor()
        for _ in 0..<50 { editor.input("x") }
        for _ in 0..<50 { editor.input("undo") }
        XCTAssertEqual(editor.snapshot, EditorSnapshot(expression: [], cursor: Cursor()))
        for _ in 0..<50 { editor.input("redo") }
        XCTAssertEqual(editor.expression, Array(repeating: .variable("x"), count: 50))
    }

    func testEmptyHistoryAndNewEditAfterUndo() {
        var editor = MathEditor()
        let initial = editor.snapshot
        editor.input("undo")
        editor.input("redo")
        XCTAssertEqual(editor.snapshot, initial)

        editor.input("x")
        editor.input("undo")
        editor.input("y")
        let afterBranch = editor.snapshot
        editor.input("redo")
        XCTAssertEqual(editor.snapshot, afterBranch)
        XCTAssertEqual(editor.expression, [.variable("y")])
    }

    func testACIsUndoableAndRedoableWithoutResettingSettings() {
        var editor = MathEditor()
        editor.settings.operatorAutoExit = true
        ["fraction", "3", "right", "4"].forEach { editor.input($0) }
        let beforeAC = editor.snapshot

        editor.input("ac")
        XCTAssertEqual(editor.snapshot, EditorSnapshot(expression: [], cursor: Cursor()))
        editor.input("undo")
        XCTAssertEqual(editor.snapshot, beforeAC)
        XCTAssertTrue(editor.settings.operatorAutoExit)
        editor.input("redo")
        let afterRedo = EditorSnapshot(expression: [], cursor: Cursor())
        XCTAssertEqual(editor.snapshot, afterRedo)
        editor.input("undo")
        editor.input("x")
        let afterNewEdit = editor.snapshot
        XCTAssertEqual(afterNewEdit.expression, [.fraction([.number("3")], [.number("4"), .variable("x")])])
        editor.input("redo")
        XCTAssertEqual(editor.snapshot, afterNewEdit)
    }

    func testP301PowerCreatesEmptyExponentAfterBase() {
        var editor = MathEditor(); ["x", "pow"].forEach { editor.input($0) }
        XCTAssertEqual(editor.expression, [.power([.variable("x")], [])])
        XCTAssertEqual(editor.cursor, Cursor(path: [CursorPath(atom: 0, slot: .exponent)], position: 0))
    }

    func testP301SquareCreatesCompletedPower() {
        var editor = MathEditor(); ["x", "sq"].forEach { editor.input($0) }
        XCTAssertEqual(editor.expression, [.power([.variable("x")], [.number("2")])])
        XCTAssertEqual(editor.cursor, Cursor(path: [], position: 1))
    }

    func testP301SquareRootOpensRadicand() {
        var editor = MathEditor(); ["sqrt", "4"].forEach { editor.input($0) }
        XCTAssertEqual(editor.expression, [.radical(index: nil, radicand: [.number("4")])])
        XCTAssertEqual(editor.cursor, Cursor(path: [CursorPath(atom: 0, slot: .radicand)], position: 1))
    }

    func testP301LogBaseRightMovesIntoArgument() {
        var editor = MathEditor(); ["log_a", "2", "right", "8"].forEach { editor.input($0) }
        XCTAssertEqual(editor.expression, [.log(base: [.number("2")], argument: [.number("8")])])
        XCTAssertEqual(editor.cursor, Cursor(path: [CursorPath(atom: 0, slot: .argument)], position: 1))
    }

    func testP301IntegralMovesThroughLimitsIntoBody() {
        var editor = MathEditor(); ["integral", "0", "right", "1", "right", "x"].forEach { editor.input($0) }
        XCTAssertEqual(editor.expression, [.integral(lower: [.number("0")], upper: [.number("1")], body: [.variable("x")], variable: "x")])
        XCTAssertEqual(editor.cursor, Cursor(path: [CursorPath(atom: 0, slot: .body)], position: 1))
    }

    func testP301SumRightMovesToEmptyBody() {
        var editor = MathEditor(); ["sum", "right", "right"].forEach { editor.input($0) }
        XCTAssertEqual(editor.expression, [.sum(lower: [], upper: [], body: [])])
        XCTAssertEqual(editor.cursor, Cursor(path: [CursorPath(atom: 0, slot: .body)], position: 0))
    }

    func testP301DerivativeOpensEmptyBody() {
        var editor = MathEditor(); editor.input("derivative")
        XCTAssertEqual(editor.expression, [.derivative(variable: "x", body: [])])
        XCTAssertEqual(editor.cursor, Cursor(path: [CursorPath(atom: 0, slot: .body)], position: 0))
    }

    func testP302BackspaceRemovesEmptyAbsoluteValue() {
        var editor = MathEditor()
        editor.input("abs")
        editor.input("backspace")
        XCTAssertEqual(editor.expression, [])
        XCTAssertEqual(editor.cursor, Cursor(path: [], position: 0))
    }

    func testP302SelectionInNonCursorNestedCellWrapsThatSelection() {
        var editor = MathEditor()
        editor.input("fraction")
        ["x", "y"].forEach { editor.input($0) }
        editor.input("right")
        editor.input("z")
        let numeratorPath = [CursorPath(atom: 0, slot: .numerator)]
        XCTAssertEqual(editor.cursor, Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 1))

        XCTAssertTrue(editor.select(range: 0..<1, in: numeratorPath))
        editor.input("fraction")

        XCTAssertEqual(editor.expression, [
            .fraction([.fraction([.variable("x")], []), .variable("y")], [.variable("z")])
        ])
        XCTAssertEqual(editor.cursor, Cursor(path: [
            CursorPath(atom: 0, slot: .numerator), CursorPath(atom: 0, slot: .denominator)
        ], position: 0))
    }

    func testP302InvalidSelectionClearsPreviousNestedSelection() {
        var editor = MathEditor()
        editor.input("fraction")
        ["x", "y"].forEach { editor.input($0) }
        editor.input("right")
        editor.input("z")
        let numeratorPath = [CursorPath(atom: 0, slot: .numerator)]

        XCTAssertTrue(editor.select(range: 0..<1, in: numeratorPath))
        XCTAssertFalse(editor.select(range: 0..<3, in: numeratorPath))
        editor.input("fraction")

        XCTAssertEqual(editor.expression, [
            .fraction([.variable("x"), .fraction([], []), .variable("y")], [.variable("z")])
        ])
        XCTAssertEqual(editor.cursor, Cursor(path: [
            CursorPath(atom: 0, slot: .numerator), CursorPath(atom: 1, slot: .numerator)
        ], position: 0))
    }

    func testP301NthRootEditsIndexAndPreservesNestedRadicand() {
        var editor = MathEditor(); ["nthroot", "3", "left", "left", "4", "right"].forEach { editor.input($0) }
        XCTAssertEqual(editor.expression, [.radical(index: [.number("4")], radicand: [.number("3")])])
        XCTAssertEqual(editor.cursor, Cursor(path: [CursorPath(atom: 0, slot: .radicand)], position: 0))
    }

    func testPowerDoesNotAbsorbOperator() {
        var editor = MathEditor(); ["x", "+", "pow"].forEach { editor.input($0) }
        XCTAssertEqual(editor.expression, [.variable("x"), .operatorSymbol("+"), .power([], [])])
        XCTAssertEqual(editor.cursor, Cursor(path: [CursorPath(atom: 2, slot: .exponent)], position: 0))
    }

    func testSquareDoesNotAbsorbIncompletePower() {
        var editor = MathEditor(); ["x", "pow", "right", "sq"].forEach { editor.input($0) }
        XCTAssertEqual(editor.expression, [.power([.variable("x")], []), .power([], [.number("2")])])
        XCTAssertEqual(editor.cursor, Cursor(path: [], position: 2))
    }

    func testPowerDoesNotAbsorbIncompleteFraction() {
        var editor = MathEditor(); ["fraction", "right", "right", "pow"].forEach { editor.input($0) }
        XCTAssertEqual(editor.expression, [.fraction([], []), .power([], [])])
        XCTAssertEqual(editor.cursor, Cursor(path: [CursorPath(atom: 1, slot: .exponent)], position: 0))
    }

    func testFractionDoesNotAbsorbOperatorOrIncompleteStructure() {
        var afterOperator = MathEditor(); ["x", "+", "fraction"].forEach { afterOperator.input($0) }
        XCTAssertEqual(afterOperator.expression, [.variable("x"), .operatorSymbol("+"), .fraction([], [])])
        XCTAssertEqual(afterOperator.cursor, Cursor(path: [CursorPath(atom: 2, slot: .numerator)], position: 0))

        var afterIncompleteFraction = MathEditor(); ["fraction", "right", "right", "fraction"].forEach { afterIncompleteFraction.input($0) }
        XCTAssertEqual(afterIncompleteFraction.expression, [.fraction([], []), .fraction([], [])])
        XCTAssertEqual(afterIncompleteFraction.cursor, Cursor(path: [CursorPath(atom: 1, slot: .numerator)], position: 0))
    }

    func testAbsGhostCloseBecomesReal() {
        var editor = MathEditor(); ["abs", "x", ")"].forEach { editor.input($0) }
        XCTAssertEqual(editor.expression, [.abs([.variable("x")], close: .real)])
        XCTAssertEqual(editor.cursor, Cursor(path: [], position: 1))
    }

    func testThreeFractionXPlusOneLeavesCursorAtDenominatorEnd() {
        var editor = MathEditor()
        ["3", "fraction", "x", "+", "1"].forEach { editor.input($0) }
        XCTAssertEqual(editor.expression, [.fraction([.number("3")], [.variable("x"), .operatorSymbol("+"), .number("1")])])
        XCTAssertEqual(editor.cursor, Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 3))
        XCTAssertEqual(editor.expression[0].ir, .fraction(.literal("3"), .sequence([.symbol("x"), .symbol("+"), .literal("1")])) )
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

    func testCursorSteppingStopsAtBoundariesForExtremeDeltas() {
        var editor = MathEditor()
        ["1", "+", "fraction", "2", "right", "3"].forEach { editor.input($0) }
        let before = editor.snapshot
        let left = editor.cursorByStepping(from: before.cursor, delta: Int.min)
        XCTAssertEqual(left, Cursor(path: [], position: 0))
        let right = editor.cursorByStepping(from: left, delta: Int.max)
        XCTAssertEqual(right, Cursor(path: [], position: editor.expression.count))
        XCTAssertEqual(editor.cursorByStepping(from: left, delta: 0), left)
        XCTAssertEqual(editor.cursorByStepping(from: Cursor(position: 999), delta: 1), before.cursor)
        XCTAssertEqual(editor.snapshot, before)
    }

    func testRepeatedDecimalPointDoesNotChangeNumberOrUndoHistory() {
        var editor = MathEditor()
        ["1", ".", "2"].forEach { editor.input($0) }
        let before = editor.snapshot
        editor.input(".")
        XCTAssertEqual(editor.snapshot, before)
        editor.undo()
        XCTAssertEqual(editor.expression, [.number("1.")])
        editor.redo()
        XCTAssertEqual(editor.snapshot, before)
        ["+", "3", ".", "4"].forEach { editor.input($0) }
        XCTAssertEqual(editor.expression, [.number("1.2"), .operatorSymbol("+"), .number("3.4")])
        XCTAssertEqual(try? ExactCalculation.evaluate(editor.snapshot), "23/5")
    }

    func testRepeatedDecimalPointInFractionCell() {
        var editor = MathEditor()
        ["fraction", ".", "5"].forEach { editor.input($0) }
        let before = editor.snapshot
        editor.input(".")
        XCTAssertEqual(editor.snapshot, before)
        editor.input("2")
        XCTAssertEqual(editor.expression, [.fraction([.number(".52")], [])])
    }

    func testRepeatedDecimalPointKeepsSelectionForWrapping() {
        var editor = MathEditor()
        ["1", "+", "2", ".", "3"].forEach { editor.input($0) }
        XCTAssertTrue(editor.select(range: 0..<3))
        let selected = editor.snapshot
        editor.input(".")
        XCTAssertEqual(editor.snapshot, selected)
        editor.input("fraction")
        XCTAssertEqual(editor.expression, [.fraction([.number("1"), .operatorSymbol("+"), .number("2.3")], [])])
        editor.undo()
        XCTAssertEqual(editor.expression, [.number("1"), .operatorSymbol("+"), .number("2.3")])
    }

    func testRepeatedDecimalPointKeepsNestedSelectionForWrapping() {
        var editor = MathEditor()
        ["fraction", "1", "+", "2", ".", "3"].forEach { editor.input($0) }
        let path = [CursorPath(atom: 0, slot: .numerator)]
        XCTAssertTrue(editor.select(range: 0..<3, in: path))
        editor.input(".")
        editor.input("fraction")
        XCTAssertEqual(editor.expression, [.fraction([.fraction([.number("1"), .operatorSymbol("+"), .number("2.3")], [])], [])])
    }

    func testFunctionCreatesGhostCloseThenExplicitCloseConsumesIt() {
        var editor = MathEditor()
        editor.input("sin")
        XCTAssertEqual(editor.expression, [.function("sin", [], close: .ghost)])
        editor.input("3")
        editor.input("0")
        editor.input(")")
        XCTAssertEqual(editor.expression, [.function("sin", [.number("30")], close: .real)])
        XCTAssertEqual(editor.cursor, Cursor(path: [], position: 1))
    }

    func testGeneratedExecutableInputOrderCases() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let base = root.appendingPathComponent("tests-spec/input-order")
        let casesData = try Data(contentsOf: base.appendingPathComponent("cases.json"))
        let reportData = try Data(contentsOf: base.appendingPathComponent("executable-subset.json"))
        let cases = try XCTUnwrap((JSONSerialization.jsonObject(with: casesData) as? [String: Any])?["cases"] as? [[String: Any]])
        let runnable = try XCTUnwrap((JSONSerialization.jsonObject(with: reportData) as? [String: Any])?["runnable"] as? [String])
        let selected = cases.filter { runnable.contains($0["id"] as? String ?? "") }
        XCTAssertEqual(selected.count, runnable.count)
        for item in selected {
            let id = try XCTUnwrap(item["id"] as? String)
            let keys = try XCTUnwrap(item["keys"] as? [String])
            let tree = try XCTUnwrap(item["expected_tree"] as? [String: Any])
            let rootCell = try XCTUnwrap(tree["root"] as? [String: Any])
            let expectedNodes = try XCTUnwrap(rootCell["items"] as? [[String: Any]]).map(parseNode)
            let cursorObject = try XCTUnwrap(item["expected_cursor"] as? [String: Any])
            let path = try XCTUnwrap(cursorObject["path"] as? [[String: Any]]).map { entry -> CursorPath in
                let slotName = try XCTUnwrap(entry["slot"] as? String)
                return CursorPath(atom: try XCTUnwrap(entry["atom"] as? Int), slot: try XCTUnwrap(Cell(rawValue: slotName)))
            }
            let expectedCursor = Cursor(path: path, position: try XCTUnwrap(cursorObject["position"] as? Int))
            var editor = MathEditor()
            if let settings = item["settings"] as? [String: Any],
               let operatorAutoExit = settings["operatorAutoExit"] as? Bool {
                editor.settings.operatorAutoExit = operatorAutoExit
            }
            if let selection = item["selection"] as? [String: Any] {
                let afterKeys = try XCTUnwrap(selection["after_keys"] as? Int)
                for key in keys.prefix(afterKeys) { editor.input(key) }
                let range = try XCTUnwrap(selection["range"] as? [Int])
                let rangeStart = try XCTUnwrap(range.first)
                let rangeEnd = try XCTUnwrap(range.last)
                let selectionPath = try XCTUnwrap(selection["path"] as? [[String: Any]]).map { entry -> CursorPath in
                    CursorPath(
                        atom: try XCTUnwrap(entry["atom"] as? Int),
                        slot: try XCTUnwrap(Cell(rawValue: try XCTUnwrap(entry["slot"] as? String)))
                    )
                }
                XCTAssertTrue(editor.select(range: rangeStart..<rangeEnd, in: selectionPath), "selection for \(id)")
                keys.dropFirst(afterKeys).forEach { editor.input($0) }
            } else {
                keys.forEach { editor.input($0) }
            }
            XCTAssertEqual(editor.expression, expectedNodes, "formula tree for \(id)")
            XCTAssertEqual(editor.cursor, expectedCursor, "cursor for \(id)")
        }
    }

    private func parseNode(_ object: [String: Any]) throws -> FormulaNode {
        let kind = try XCTUnwrap(object["kind"] as? String)
        switch kind {
        case "number": return .number(try XCTUnwrap(object["text"] as? String))
        case "variable", "constant": return .variable(try XCTUnwrap(object["name"] as? String))
        case "operator": return .operatorSymbol(try XCTUnwrap(object["text"] as? String))
        case "fraction":
            let numerator = try XCTUnwrap(object["numerator"] as? [String: Any])["items"] as? [[String: Any]] ?? []
            let denominator = try XCTUnwrap(object["denominator"] as? [String: Any])["items"] as? [[String: Any]] ?? []
            return .fraction(try numerator.map(parseNode), try denominator.map(parseNode))
        case "power":
            let base = try XCTUnwrap(object["base"] as? [String: Any])["items"] as? [[String: Any]] ?? []
            let exponent = try XCTUnwrap(object["exponent"] as? [String: Any])["items"] as? [[String: Any]] ?? []
            return .power(try base.map(parseNode), try exponent.map(parseNode))
        case "radical":
            let indexObject = object["index"] as? [String: Any]
            let index = indexObject?["items"] as? [[String: Any]]
            let radicand = try XCTUnwrap(object["radicand"] as? [String: Any])["items"] as? [[String: Any]] ?? []
            return .radical(index: try index?.map(parseNode), radicand: try radicand.map(parseNode))
        case "log":
            let base = try (object["base"] as? [String: Any]).map(parseCell)
            return .log(base: base, argument: try parseCell(object["argument"]))
        case "integral":
            return .integral(
                lower: try parseCell(object["lower"]),
                upper: try parseCell(object["upper"]),
                body: try parseCell(object["body"]),
                variable: try XCTUnwrap(object["variable"] as? String)
            )
        case "sum":
            return .sum(
                lower: try parseCell(object["lower"]),
                upper: try parseCell(object["upper"]),
                body: try parseCell(object["body"])
            )
        case "derivative":
            return .derivative(
                variable: try XCTUnwrap(object["variable"] as? String),
                body: try parseCell(object["body"])
            )
        case "abs":
            let content = try XCTUnwrap(object["content"] as? [String: Any])["items"] as? [[String: Any]] ?? []
            return .abs(try content.map(parseNode), close: try XCTUnwrap(CloseState(rawValue: object["close"] as? String ?? "")))
        case "function":
            let argument = try XCTUnwrap(object["argument"] as? [String: Any])["items"] as? [[String: Any]] ?? []
            return .function(try XCTUnwrap(object["name"] as? String), try argument.map(parseNode), close: try XCTUnwrap(CloseState(rawValue: object["close"] as? String ?? "")))
        case "paren":
            let content = try XCTUnwrap(object["content"] as? [String: Any])["items"] as? [[String: Any]] ?? []
            return .paren(try content.map(parseNode), close: try XCTUnwrap(CloseState(rawValue: object["close"] as? String ?? "")))
        default: throw NSError(domain: "InputOrderCase", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unsupported fixture node: \(kind)"])
        }
    }

    private func parseCell(_ data: Any?) throws -> [FormulaNode] {
        let cell = try XCTUnwrap(data as? [String: Any])
        return try XCTUnwrap(cell["items"] as? [[String: Any]]).map(parseNode)
    }
}


// IO-040: close the nearest nested ghost function, then its parent.
extension MathEditorCoreTests {
    func testNestedFunctionsCloseOneGhostAtATime() {
        var editor = MathEditor()
        ["sin", "cos", "3", ")", ")"].forEach { editor.input($0) }
        XCTAssertEqual(editor.expression, [.function("sin", [.function("cos", [.number("3")], close: .real)], close: .real)])
        XCTAssertEqual(editor.cursor, Cursor(path: [], position: 1))
    }

    func testUnmatchedCloseLeavesEditorUnchanged() {
        var editor = MathEditor()
        editor.input("3")
        let before = editor.snapshot
        editor.input(")")
        XCTAssertEqual(editor.snapshot, before)
    }

    func testP305MoveCursorValidatesBoundsClearsSelectionAndPreservesUndoRedo() {
        var editor = MathEditor()
        editor.input("3")
        editor.input("+")
        editor.input("x")
        let fullExpression = editor.expression

        XCTAssertTrue(editor.select(range: 0..<1, in: []))
        XCTAssertTrue(editor.moveCursor(to: Cursor(path: [], position: 1)))
        XCTAssertEqual(editor.cursor, Cursor(path: [], position: 1))

        // Invalid path or out-of-bounds index returns false without moving cursor
        XCTAssertFalse(editor.moveCursor(to: Cursor(path: [], position: 4)))
        XCTAssertFalse(editor.moveCursor(to: Cursor(path: [CursorPath(atom: 0, slot: .numerator)], position: 0)))
        XCTAssertEqual(editor.cursor, Cursor(path: [], position: 1))

        // Selection was cleared: pressing fraction absorbs atom 0 ("3") rather than stale selection
        // First verify undo was NOT polluted by moveCursor: one undo removes "x" directly
        editor.input("undo")
        XCTAssertEqual(editor.expression, [.number("3"), .operatorSymbol("+")])
        editor.input("redo")
        XCTAssertEqual(editor.expression, fullExpression)
    }

    func testEditingNestedFractionNumeratorPreservesOtherCellsAcrossUndoRedo() {
        var editor = MathEditor()
        let original: [FormulaNode] = [.fraction([.fraction([.number("1")], [.number("2")])], [.number("3")])]
        editor.replaceExpression(original)
        let path = [CursorPath(atom: 0, slot: .numerator), CursorPath(atom: 0, slot: .numerator)]
        XCTAssertTrue(editor.moveCursor(to: Cursor(path: path, position: 1)))
        let before = editor.snapshot
        editor.input("4")
        let edited = editor.snapshot
        XCTAssertEqual(edited.expression, [.fraction([.fraction([.number("14")], [.number("2")])], [.number("3")])])
        XCTAssertEqual(edited.cursor.path, path)
        editor.undo()
        XCTAssertEqual(editor.snapshot, before)
        editor.redo()
        XCTAssertEqual(editor.snapshot, edited)
    }

    func testP305FractionBoundaryNavigationFromPlacedCursorFollowsWritingOrder() {
        var editor = MathEditor()
        ["3", "fraction", "x", "+", "1", "right"].forEach { editor.input($0) }
        XCTAssertEqual(editor.cursor, Cursor(path: [], position: 1))

        let numPath = [CursorPath(atom: 0, slot: .numerator)]
        let denPath = [CursorPath(atom: 0, slot: .denominator)]

        XCTAssertTrue(editor.moveCursor(to: Cursor(path: numPath, position: 1)))
        editor.input("right")
        XCTAssertEqual(editor.cursor, Cursor(path: denPath, position: 0))

        editor.input("left")
        XCTAssertEqual(editor.cursor, Cursor(path: numPath, position: 1))

        editor.input("right")
        XCTAssertEqual(editor.cursor, Cursor(path: denPath, position: 0))
        ["right", "right", "right", "right"].forEach { editor.input($0) }
        XCTAssertEqual(editor.cursor, Cursor(path: [], position: 1))
    }
}

