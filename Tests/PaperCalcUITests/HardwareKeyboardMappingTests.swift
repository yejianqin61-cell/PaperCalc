import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class HardwareKeyboardMappingTests: XCTestCase {
    func testMappingAndSystemShortcuts() {
        for digit in 0...9 {
            XCTAssertEqual(HardwareKeyboardMapping.label(for: .character(String(digit))), String(digit))
        }
        for symbol in ["+", "-", "*", "/", ".", "(", ")", "%", "="] {
            XCTAssertEqual(HardwareKeyboardMapping.label(for: .character(symbol)), symbol)
        }
        XCTAssertEqual(HardwareKeyboardMapping.label(for: .character("^")), "xⁿ")
        XCTAssertEqual(HardwareKeyboardMapping.label(for: .character("x")), "x")
        XCTAssertEqual(HardwareKeyboardMapping.label(for: .character("a")), "A")
        XCTAssertEqual(HardwareKeyboardMapping.label(for: .character("e")), "e")
        XCTAssertEqual(HardwareKeyboardMapping.label(for: .character("E")), "E")
        XCTAssertEqual(HardwareKeyboardMapping.label(for: .left), "←")
        XCTAssertEqual(HardwareKeyboardMapping.label(for: .right), "→")
        XCTAssertNil(HardwareKeyboardMapping.label(for: .left, modifiers: .shift))
        XCTAssertNil(HardwareKeyboardMapping.label(for: .right, modifiers: .shift))
        XCTAssertEqual(HardwareKeyboardMapping.label(for: .backspace), "⌫")
        XCTAssertEqual(HardwareKeyboardMapping.label(for: .enter), "=")
        XCTAssertEqual(HardwareKeyboardMapping.label(for: .character("z"), modifiers: .command), "↶")
        XCTAssertEqual(HardwareKeyboardMapping.label(for: .character("Z"), modifiers: [.command, .shift]), "↷")
        XCTAssertNil(HardwareKeyboardMapping.label(for: .character("c"), modifiers: .command))
        XCTAssertNil(HardwareKeyboardMapping.label(for: .character("2"), modifiers: .option))
        XCTAssertNil(HardwareKeyboardMapping.label(for: .character("2"), modifiers: .control))
        XCTAssertNil(HardwareKeyboardMapping.label(for: .character("١")))
        XCTAssertNil(HardwareKeyboardMapping.label(for: .character("12")))
    }

    func testHardwareEventsDriveCalculatorAndUndo() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in [HardwareKeyboardKey.character("2"), .character("+"), .character("3"), .enter] {
                XCTAssertTrue(model.sendHardwareKey(key))
            }
            XCTAssertEqual(model.calculationResult, "5")
            model.sendKey("AC")
            XCTAssertTrue(model.sendHardwareKey(.character("1")))
            XCTAssertTrue(model.sendHardwareKey(.character("2")))
            XCTAssertTrue(model.sendHardwareKey(.character("z"), modifiers: .command))
            XCTAssertEqual(model.calculationPreview, "1")
            XCTAssertTrue(model.sendHardwareKey(.character("Z"), modifiers: [.command, .shift]))
            XCTAssertEqual(model.calculationPreview, "12")
            let before = model.snapshot
            XCTAssertFalse(model.sendHardwareKey(.character("c"), modifiers: .command))
            XCTAssertEqual(model.snapshot, before)
            XCTAssertTrue(model.sendHardwareKey(.backspace))
            XCTAssertEqual(model.calculationPreview, "1")
        }
    }

    func testTextFieldFocusLeavesHardwareKeysUnconsumed() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "+", "2"] { model.sendKey(key) }
            let before = model.snapshot
            for key in [HardwareKeyboardKey.character("7"), .backspace, .left, .right, .enter] {
                XCTAssertFalse(model.sendHardwareKey(key, isTextInputFocused: true))
            }
            XCTAssertFalse(model.sendHardwareKey(.left, modifiers: .shift, isTextInputFocused: true))
            XCTAssertFalse(model.sendHardwareKey(.character("z"), modifiers: .command, isTextInputFocused: true))
            XCTAssertEqual(model.snapshot, before)
            XCTAssertNil(model.editor.selection)
            XCTAssertTrue(model.sendHardwareKey(.backspace))
            XCTAssertNotEqual(model.snapshot, before)
        }
    }

    func testShiftArrowsSelectReverseAndDeleteAtoms() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "+", "2"] { model.sendKey(key) }
            XCTAssertTrue(model.sendHardwareKey(.left, modifiers: .shift))
            XCTAssertEqual(model.editor.selection?.range, 2..<3)
            XCTAssertTrue(model.sendHardwareKey(.left, modifiers: .shift))
            XCTAssertEqual(model.editor.selection?.range, 1..<3)
            XCTAssertTrue(model.sendHardwareKey(.right, modifiers: .shift))
            XCTAssertEqual(model.editor.selection?.range, 2..<3)
            XCTAssertTrue(model.sendHardwareKey(.right, modifiers: .shift))
            XCTAssertNil(model.editor.selection)
            XCTAssertTrue(model.sendHardwareKey(.left, modifiers: .shift))
            XCTAssertTrue(model.sendHardwareKey(.backspace))
            XCTAssertNil(model.editor.selection)
            XCTAssertEqual(model.editor.expression.count, 2)
        }
    }

    @MainActor
    func testSelectionEventsFollowQueuedTypingDuringAbsorbAnimation() async {
        let model = CalculatorScreenModel(enableAnimation: true)
        model.sendKey("3")
        model.sendKey("▭/▭")
        XCTAssertTrue(model.animator.isAnimating)
        model.sendKey("4")
        XCTAssertTrue(model.sendHardwareKey(.left, modifiers: .shift))
        model.sendKey("5")
        await model.animator.waitForCompletion()
        XCTAssertEqual(model.editor.expression, [.fraction([.number("3")], [.number("5")])])
        XCTAssertNil(model.editor.selection)
        XCTAssertTrue(model.sendHardwareKey(.character("z"), modifiers: .command))
        XCTAssertEqual(model.editor.expression, [.fraction([.number("3")], [.number("4")])])
    }

    func testDirectSelectionNotifiesAndCanBeReplaced() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "+", "2"] { model.sendKey(key) }
            var changes = 0
            model.onStateChange = { changes += 1 }
            XCTAssertTrue(model.select(from: Cursor(position: 3), to: Cursor(position: 1)))
            XCTAssertEqual(model.editor.selection?.range, 1..<3)
            XCTAssertEqual(changes, 1)
            XCTAssertTrue(model.select(from: Cursor(position: 3), to: Cursor(position: 1)))
            XCTAssertEqual(changes, 1)
            XCTAssertFalse(model.select(from: Cursor(position: 3), to: Cursor(position: 4)))
            XCTAssertEqual(model.editor.selection?.range, 1..<3)
            model.sendKey("7")
            XCTAssertEqual(model.editor.expression, [.number("17")])
            model.sendKey("↶")
            XCTAssertEqual(model.editor.expression, [.number("1"), .operatorSymbol("+"), .number("2")])
        }
    }

    func testAccessibilityCursorStepUsesEditorNavigation() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            model.sendKey("1")
            model.sendKey("+")
            model.sendKey("2")
            XCTAssertTrue(model.moveCursorByAccessibilityStep(-1))
            XCTAssertEqual(model.snapshot.cursor, Cursor(position: 2))
            XCTAssertTrue(model.moveCursorByAccessibilityStep(1))
            XCTAssertEqual(model.snapshot.cursor, Cursor(position: 3))
            XCTAssertFalse(model.moveCursorByAccessibilityStep(2))
            XCTAssertEqual(model.snapshot.cursor, Cursor(position: 3))
        }
    }

    func testAccessibilityStepEntersFractionCellThroughModel() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            model.sendKey("3")
            model.sendKey("▭/▭")
            XCTAssertTrue(model.moveCursor(to: Cursor(position: 0)))
            XCTAssertTrue(model.moveCursorByAccessibilityStep(1))
            XCTAssertEqual(model.snapshot.cursor, Cursor(path: [CursorPath(atom: 0, slot: .numerator)], position: 0))
            XCTAssertTrue(model.moveCursorByAccessibilityStep(-1))
            XCTAssertEqual(model.snapshot.cursor, Cursor(position: 0))
        }
    }

    @MainActor
    func testDirectSelectionIsRejectedDuringAnimation() async {
        let model = CalculatorScreenModel(enableAnimation: true)
        model.sendKey("3")
        model.sendKey("▭/▭")
        XCTAssertTrue(model.animator.isAnimating)
        let before = model.snapshot
        XCTAssertFalse(model.select(from: before.cursor, to: before.cursor))
        XCTAssertFalse(model.moveCursorByAccessibilityStep(-1))
        XCTAssertEqual(model.snapshot, before)
        await model.animator.waitForCompletion()
    }
}
