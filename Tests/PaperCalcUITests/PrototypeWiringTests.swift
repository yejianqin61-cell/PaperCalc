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

    try await Task.sleep(nanoseconds: 220_000_000)

    return Case3Result(
        wasAnimatingInitially: wasAnimatingInitially,
        totalDurationMs: totalDurationMs,
        initialQueue: initialQueue,
        isAnimatingAfter: model.animator.isAnimating,
        finalQueue: model.animator.queuedKeys,
        finalSnapshot: model.snapshot
    )
}
