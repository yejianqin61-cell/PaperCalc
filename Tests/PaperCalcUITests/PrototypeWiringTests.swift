import XCTest
import MathEditorCore
import PaperCalcUI

final class PrototypeWiringTests: XCTestCase {

    // Case 1: Press 3 then ▭/▭ -> numerator is 3, cursor in denominator at 0
    func testCase1_ThreeThenFractionAbsorbsIntoNumerator() async {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            model.sendKey("3")
            model.sendKey("▭/▭")
            return model.snapshot
        }

        XCTAssertEqual(
            snapshot.expression,
            [.fraction([.number("3")], [])]
        )
        XCTAssertEqual(
            snapshot.cursor,
            Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 0)
        )
    }

    // Case 2: Follow with x, +, 1 -> denominator becomes x+1, cursor at denominator end (3)
    func testCase2_ContinueWithXPlusOneFillsDenominator() async {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["3", "▭/▭", "x", "+", "1"] {
                model.sendKey(key)
            }
            return model.snapshot
        }

        XCTAssertEqual(
            snapshot.expression,
            [
                .fraction(
                    [.number("3")],
                    [.variable("x"), .operatorSymbol("+"), .number("1")]
                )
            ]
        )
        XCTAssertEqual(
            snapshot.cursor,
            Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 3)
        )
    }

    // Case 3: Press 3, ▭/▭, then immediately x during 150ms animation -> x queues and enters denominator after 150ms
    func testCase3_KeyPressedDuring150msAbsorbAnimationQueuesWithoutLoss() async throws {
        let result = try await runCase3OnMainActor()

        XCTAssertTrue(result.wasAnimatingInitially)
        XCTAssertEqual(result.totalDurationMs, 150)
        XCTAssertEqual(result.initialQueue, ["x"])
        XCTAssertFalse(result.isAnimatingAfter)
        XCTAssertTrue(result.finalQueue.isEmpty)
        XCTAssertEqual(
            result.finalSnapshot.expression,
            [.fraction([.number("3")], [.variable("x")])]
        )
        XCTAssertEqual(
            result.finalSnapshot.cursor,
            Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 1)
        )
    }

    // F5 Case 1 & 2: Parenthesis input and absorbing whole parenthesized expression into fraction numerator
    func testParenthesisInputAndWholeGroupAbsorption() async {
        let (closedSnap, transition, afterFracSnap) = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["(", "2", "+", "3", ")"] {
                model.sendKey(key)
            }
            let closed = model.snapshot
            model.sendKey("▭/▭")
            let afterFrac = model.snapshot
            let detected = AbsorbTransition.detect(before: closed, after: afterFrac)
            return (closed, detected, afterFrac)
        }

        let expectedParen = FormulaNode.paren(
            [.number("2"), .operatorSymbol("+"), .number("3")],
            close: .real
        )
        XCTAssertEqual(closedSnap.expression, [expectedParen])
        XCTAssertEqual(closedSnap.cursor, Cursor(path: [], position: 1))

        XCTAssertNotNil(transition)
        XCTAssertEqual(transition?.absorbedDisplayText, "(2+3)")
        XCTAssertEqual(afterFracSnap.expression, [.fraction([expectedParen], [])])
        XCTAssertEqual(
            afterFracSnap.cursor,
            Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 0)
        )
    }

    // F5 Case 3: Fraction absorption inside an open parenthesis content cell
    func testFractionAbsorptionInsideParenthesisContentCell() async {
        let (transition, afterSnap) = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["(", "2", "+", "3"] {
                model.sendKey(key)
            }
            let before = model.snapshot
            model.sendKey("▭/▭")
            let after = model.snapshot
            return (AbsorbTransition.detect(before: before, after: after), after)
        }

        XCTAssertNotNil(transition)
        XCTAssertEqual(transition?.parentCellPath, [CursorPath(atom: 0, slot: .content)])
        XCTAssertEqual(transition?.absorbedDisplayText, "3")
        XCTAssertEqual(
            afterSnap.cursor,
            Cursor(
                path: [
                    CursorPath(atom: 0, slot: .content),
                    CursorPath(atom: 2, slot: .denominator)
                ],
                position: 0
            )
        )
    }

    // F5 Case 4: Left and right cursor navigation keys wired through KeyMap
    func testLeftAndRightCursorKeysNavigateAcrossFraction() async {
        let (afterRight, afterLeft) = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["3", "▭/▭", "x", "→"] {
                model.sendKey(key)
            }
            let rightSnap = model.snapshot
            model.sendKey("←")
            let leftSnap = model.snapshot
            return (rightSnap, leftSnap)
        }

        XCTAssertEqual(afterRight.cursor, Cursor(path: [], position: 1))
        XCTAssertEqual(afterLeft.cursor, Cursor(path: [], position: 0))
    }

    // M1 P3-04 Case 5 (CalculatorScreenModel layer): DEG/RAD toolbar state above formula editor toggles between DEG and RAD outside keyboard cells
    func testP304Case5_AngleUnitModelTogglesBetweenDegAndRadOutsideKeyboard() async {
        let (initialText, afterFirstToggle, afterSecondToggle, stateChangeCount) = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            var changes = 0
            model.onStateChange = { changes += 1 }

            let initial = model.visibleAngleUnitText
            model.toggleAngleUnit()
            let first = model.visibleAngleUnitText
            model.toggleAngleUnit()
            let second = model.visibleAngleUnitText
            return (initial, first, second, changes)
        }

        XCTAssertEqual(AngleUnit.allCases.map(\.visibleText), ["DEG", "RAD"])
        XCTAssertEqual(initialText, "DEG")
        XCTAssertEqual(afterFirstToggle, "RAD")
        XCTAssertEqual(afterSecondToggle, "DEG")
        XCTAssertEqual(stateChangeCount, 2)

        for page in KeyboardPage.allCases {
            for key in page.allRows.joined() {
                XCTAssertNotEqual(key.label.uppercased(), "DEG")
                XCTAssertNotEqual(key.label.uppercased(), "RAD")
            }
        }
    }
}

private struct Case3Result: Sendable {
    let wasAnimatingInitially: Bool
    let totalDurationMs: Int
    let initialQueue: [String]
    let isAnimatingAfter: Bool
    let finalQueue: [String]
    let finalSnapshot: EditorSnapshot
}

@MainActor
private func runCase3OnMainActor() async throws -> Case3Result {
    let model = CalculatorScreenModel(enableAnimation: true)
    model.sendKey("3")
    model.sendKey("▭/▭")

    let wasAnimatingInitially = model.animator.isAnimating
    let totalDurationMs = model.animator.totalDurationMs

    model.sendKey("x")
    let initialQueue = model.animator.queuedKeys

    await model.animator.waitForCompletion()

    return Case3Result(
        wasAnimatingInitially: wasAnimatingInitially,
        totalDurationMs: totalDurationMs,
        initialQueue: initialQueue,
        isAnimatingAfter: model.animator.isAnimating,
        finalQueue: model.animator.queuedKeys,
        finalSnapshot: model.snapshot
    )
}
