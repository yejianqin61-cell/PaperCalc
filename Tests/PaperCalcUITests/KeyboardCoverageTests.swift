import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class KeyboardCoverageTests: XCTestCase {
    func testEveryFormulaKeyOnTheKeyboardEditsTheFormula() async {
        await MainActor.run {
            var silent: [String] = []
            for page in KeyboardPage.allCases {
                for row in page.pageRows {
                    for key in row where key.category != .ctl {
                        for label in [key.label] + key.variants where !silent.contains(label) {
                            let model = CalculatorScreenModel(enableAnimation: false)
                            model.sendKey(label)
                            if model.snapshot.expression.isEmpty { silent.append(label) }
                        }
                    }
                }
            }
            XCTAssertEqual(silent, [])
        }
    }

    func testEveryOperatorKeyBelowThePagesEditsTheFormula() async {
        await MainActor.run {
            let silent = KeyboardPage.operatorRow.map(\.label).filter { label in
                let model = CalculatorScreenModel(enableAnimation: false)
                model.sendKey("(")
                model.sendKey("1")
                let before = model.snapshot.expression
                model.sendKey(label)
                return model.snapshot.expression == before
            }
            XCTAssertEqual(KeyboardPage.operatorRow.count, 6)
            XCTAssertEqual(silent, [])
        }
    }

    func testBinaryLogarithmKeyWaitsForItsArgumentAndUndoesAsOneKey() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            model.sendKey("log₂")
            model.sendKey("8")
            XCTAssertEqual(model.snapshot.expression, [.log(base: [.number("2")], argument: [.number("8")])])
            model.sendKey("↶")
            model.sendKey("↶")
            XCTAssertEqual(model.snapshot.expression, [])
        }
    }
}
