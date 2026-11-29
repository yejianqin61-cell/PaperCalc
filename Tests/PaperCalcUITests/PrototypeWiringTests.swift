import XCTest
import MathEditorCore
import PaperCalcUI

@MainActor
final class PrototypeWiringTests: XCTestCase {

    // Case 1: Press 3 then ▭/▭ -> numerator is 3, cursor in denominator at 0
    func testCase1_ThreeThenFractionAbsorbsIntoNumerator() {
        let model = CalculatorScreenModel(enableAnimation: false)
        model.sendKey("3")
        model.sendKey("▭/▭")

        XCTAssertEqual(
            model.snapshot.expression,
            [.fraction([.number("3")], [])]
        )
        XCTAssertEqual(
            model.snapshot.cursor,
            Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 0)
        )
    }

    // Case 2: Follow with x, +, 1 -> denominator becomes x+1, cursor at denominator end (3)
    func testCase2_ContinueWithXPlusOneFillsDenominator() {
        let model = CalculatorScreenModel(enableAnimation: false)
        for key in ["3", "▭/▭", "x", "+", "1"] {
            model.sendKey(key)
        }

        XCTAssertEqual(
            model.snapshot.expression,
            [
                .fraction(
                    [.number("3")],
                    [.variable("x"), .operatorSymbol("+"), .number("1")]
                )
            ]
        )
        XCTAssertEqual(
            model.snapshot.cursor,
            Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 3)
        )
    }

    // Case 3: Press 3, ▭/▭, then immediately x during 150ms animation -> x queues and enters denominator after 150ms
    func testCase3_KeyPressedDuring150msAbsorbAnimationQueuesWithoutLoss() async throws {
        let model = CalculatorScreenModel(enableAnimation: true)
        model.sendKey("3")
        model.sendKey("▭/▭")

        XCTAssertTrue(model.animator.isAnimating)
        XCTAssertEqual(model.animator.totalDurationMs, 150)

        // Immediately press x while animation is running
        model.sendKey("x")
        XCTAssertEqual(model.animator.queuedKeys, ["x"])

        // Wait for 150ms animation to finish and drain queued keys
        try await Task.sleep(nanoseconds: 220_000_000)

        XCTAssertFalse(model.animator.isAnimating)
        XCTAssertTrue(model.animator.queuedKeys.isEmpty)
        XCTAssertEqual(
            model.snapshot.expression,
            [.fraction([.number("3")], [.variable("x")])]
        )
        XCTAssertEqual(
            model.snapshot.cursor,
            Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 1)
        )
    }
}
