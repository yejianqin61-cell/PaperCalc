import XCTest
import PaperCalcUI

final class KeyboardTests: XCTestCase {

    // Case 1: Basic page has 4 rows x 6 cols, row 0 is ▭/▭ xⁿ x² 7 8 9
    func testCase1_BasicPageLayoutMatchesSpec() {
        let rows = KeyboardPage.basic.pageRows
        XCTAssertEqual(rows.count, 4)
        for row in rows {
            XCTAssertEqual(row.count, 6)
        }
        XCTAssertEqual(rows[0].map(\.label), ["▭/▭", "xⁿ", "x²", "7", "8", "9"])
    }

    // Case 2: Every page's 6th row is ← → ANS ⌫ AC =
    func testCase2_AllPagesPersistentSixthRow() {
        XCTAssertEqual(KeyboardPage.allCases.count, 5)
        for page in KeyboardPage.allCases {
            let allRows = page.allRows
            XCTAssertEqual(allRows.count, 6)
            XCTAssertEqual(allRows[4].map(\.label), ["(", ")", "+", "−", "×", "÷"])
            XCTAssertEqual(allRows[5].map(\.label), ["←", "→", "ANS", "⌫", "AC", "="])
        }
    }

    // Case 3: No key has SHIFT or ALPHA label
    func testCase3_NoShiftOrAlphaKeysExist() {
        for page in KeyboardPage.allCases {
            for row in page.allRows {
                for key in row {
                    XCTAssertNotEqual(key.label.uppercased(), "SHIFT")
                    XCTAssertNotEqual(key.label.uppercased(), "ALPHA")
                }
            }
        }
    }

    // Case 4: Tapping "=" invokes onKey("=") exactly once
    func testCase4_TappingEqualsEmitsOnce() {
        var received: [String] = []
        var controller = KeyboardInteractionState(selectedPage: .functions)
        let eqKey = KeyboardPage.basic.allRows[5][5]
        XCTAssertEqual(eqKey.label, "=")

        controller.activateKey(eqKey) { emitted in
            received.append(emitted)
        }

        XCTAssertEqual(received, ["="])
        // Auto-return from non-basic page when pressing a page key vs persistent key:
        let sinKey = KeyboardPage.functions.pageRows[0][0]
        controller.selectedPage = .functions
        controller.activateKey(sinKey) { emitted in
            received.append(emitted)
        }
        XCTAssertEqual(received, ["=", "sin"])
        XCTAssertEqual(controller.selectedPage, .basic)
    }

    // Case 5: Long-press variants on sin are sin⁻¹, sinh, sinh⁻¹
    func testCase5_SinLongPressVariantsMatchPRD() {
        let sinKey = KeyboardPage.functions.pageRows[0][0]
        XCTAssertEqual(sinKey.label, "sin")
        XCTAssertEqual(sinKey.variants, ["sin⁻¹", "sinh", "sinh⁻¹"])

        let logKey = KeyboardPage.functions.pageRows[0][3]
        XCTAssertEqual(logKey.label, "log")
        XCTAssertEqual(logKey.variants, ["ln", "logₐ", "log₂"])
    }
}
