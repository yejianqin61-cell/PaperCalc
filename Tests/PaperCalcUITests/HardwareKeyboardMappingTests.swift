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
            XCTAssertFalse(model.sendHardwareKey(.left, modifiers: .shift))
            XCTAssertFalse(model.sendHardwareKey(.right, modifiers: .shift))
            XCTAssertEqual(model.snapshot, before)
            XCTAssertTrue(model.sendHardwareKey(.backspace))
            XCTAssertEqual(model.calculationPreview, "1")
        }
    }
}
