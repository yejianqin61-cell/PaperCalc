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
}
