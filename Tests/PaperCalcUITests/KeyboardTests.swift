import XCTest
import PaperCalcUI

final class KeyboardTests: XCTestCase {
    func testCommonKeyAccessibilityNames() {
        for (symbol, spoken) in [("⌫", "删除"), ("AC", "清空"), ("←", "光标左移"),
                                 ("→", "光标右移"), ("ANS", "上次结果"), ("▭/▭", "插入分数"),
                                 ("xⁿ", "插入幂"), ("x²", "平方"), ("√", "平方根"),
                                 ("ⁿ√", "n 次方根"), ("|x|", "绝对值"), ("(−)", "负号"),
                                 ("x⁻¹", "倒数"), ("×10ⁿ", "乘以十的幂"), ("n!", "阶乘")] {
            XCTAssertEqual(KeyDef(label: symbol).accessibilityLabel, spoken)
        }
        XCTAssertEqual(KeyDef(label: "7").accessibilityLabel, "7")
        XCTAssertEqual(KeyDef(label: "sin").accessibilityLabel, "sin")
    }

    func testCalculusPageOffersExplicitEquationRelation() {
        let key = KeyboardPage.calculus.pageRows[1][5]
        XCTAssertEqual(key.label, "方程＝")
        XCTAssertEqual(KeyMap.editorKey(for: key.label), "=")
        var emitted: [String] = []
        var state = KeyboardInteractionState(selectedPage: .calculus)
        state.activateKey(key) { emitted.append($0) }
        XCTAssertEqual(emitted, ["方程＝"])
    }

    // Case 1: Basic page has 4 rows x 6 cols, row 0 is ▭/▭ xⁿ x² 7 8 9
    func testCase1_BasicPageLayoutMatchesSpec() {
        let rows = KeyboardPage.basic.pageRows
        XCTAssertEqual(rows.count, 4)
        for row in rows {
            XCTAssertEqual(row.count, 6)
        }
        XCTAssertEqual(rows[0].map(\.label), ["▭/▭", "xⁿ", "x²", "7", "8", "9"])
    }

    func testCase2_AllPagesEndWithOperatorAndPersistentRows() {
        XCTAssertEqual(KeyboardPage.allCases.count, 4)
        for page in KeyboardPage.allCases {
            XCTAssertEqual(page.allRows.count, page.pageRows.count + 2)
            XCTAssertEqual(page.allRows.suffix(2).map { $0.map(\.label) },
                           [["(", ")", "+", "−", "×", "÷"], ["←", "→", "ANS", "⌫", "AC", "="]])
        }
    }

    func testEveryPageMatchesTheRedesignedLayoutWithoutBlankKeys() {
        let expected: [String: [String]] = [
            "基础": ["▭/▭ xⁿ x² 7 8 9", "√ ⁿ√ |x| 4 5 6", "π e % 1 2 3", "×10ⁿ x⁻¹ n! 0 . (−)"],
            "函数": ["sin cos tan log logₐ eˣ", "10ˣ nPr nCr mod |x| n!", "π e % x⁻¹ ×10ⁿ"],
            "微积分": ["∫ₐᵇ ∫ Σ d/dx ∞ dx", "x y z t θ 方程＝"],
            "变量": ["A B C D E F", "x y z STO→ RCL Clr"]
        ]
        for page in KeyboardPage.allCases {
            XCTAssertEqual(page.pageRows.map { $0.map(\.label).joined(separator: " ") }, expected[page.title], page.title)
            XCTAssertFalse(page.allRows.joined().contains { $0.label.isEmpty }, page.title)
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

    func testSwipesWalkTheFourPagesAndStopAtBothEnds() {
        XCTAssertEqual(KeyboardPage.allCases.map(\.title), ["基础", "函数", "微积分", "变量"])

        var leftward = KeyboardInteractionState()
        var visitedLeftward: [String] = []
        for _ in 0..<4 {
            leftward.handleHorizontalSwipe(translationX: -60)
            visitedLeftward.append(leftward.selectedPage.title)
        }
        XCTAssertEqual(visitedLeftward, ["函数", "微积分", "变量", "变量"])

        var rightward = leftward
        var visitedRightward: [String] = []
        for _ in 0..<4 {
            rightward.handleHorizontalSwipe(translationX: 60)
            visitedRightward.append(rightward.selectedPage.title)
        }
        XCTAssertEqual(visitedRightward, ["微积分", "函数", "基础", "基础"])
    }

    func testPersistentRowIsLastOnEveryPageAndKeepsThePageOpen() {
        let expectedPersistentLabels = ["←", "→", "ANS", "⌫", "AC", "="]
        var state = KeyboardInteractionState()

        for page in KeyboardPage.allCases {
            state.selectTab(page)
            XCTAssertEqual(state.selectedPage, page)
            let lastRow = state.visibleRows.count - 1
            XCTAssertEqual(state.visibleRows[lastRow].map(\.label), expectedPersistentLabels)

            for (column, label) in expectedPersistentLabels.enumerated() {
                XCTAssertEqual(
                    state.slotPosition(forKeyLabel: label),
                    KeyboardSlotPosition(row: lastRow, column: column),
                    "Key \(label) must stay in the last row on page \(page.title)"
                )
            }

            var emitted: [String] = []
            for key in state.visibleRows[lastRow] {
                state.activateKey(key) { emitted.append($0) }
            }
            XCTAssertEqual(emitted, expectedPersistentLabels)
            XCTAssertEqual(state.selectedPage, page)
        }
    }

    // M1 P3-04 Case 3 (model layer): sin exposes sin⁻¹, sinh, sinh⁻¹ in KeyboardInteractionState and emits selected variant
    func testP304Case3_SinVariantModelExposesAndSelectsVariants() {
        var state = KeyboardInteractionState()
        state.selectTab(.functions)

        let sinKey = state.visibleRows[0][0]
        XCTAssertEqual(sinKey.label, "sin")
        XCTAssertTrue(sinKey.hasVariants)

        state.longPressKey(sinKey)
        XCTAssertEqual(state.presentedVariants, ["sin⁻¹", "sinh", "sinh⁻¹"])

        var emitted: [String] = []
        state.selectPresentedVariant("sinh⁻¹") { emitted.append($0) }
        XCTAssertEqual(emitted, ["sinh⁻¹"])
        XCTAssertTrue(state.presentedVariants.isEmpty)
        XCTAssertEqual(state.selectedPage, .basic)
    }

    // M1 P3-04 Case 4 (model layer): log exposes ln, logₐ, log₂, maps structured key IDs, and clears state on page change
    func testP304Case4_LogVariantModelExposesVariantsAndClearsOnPageChange() {
        var state = KeyboardInteractionState()
        state.selectTab(.functions)

        state.longPressKey(labeled: "log")
        XCTAssertEqual(state.presentedVariants, ["ln", "logₐ", "log₂"])
        XCTAssertEqual(KeyMap.editorKey(for: "ln"), "ln")
        XCTAssertEqual(KeyMap.editorKey(for: "logₐ"), "log_a")

        // Pinning Functions page keeps page open when selecting logₐ variant
        state.selectTab(.functions)
        XCTAssertTrue(state.isPagePinned)
        XCTAssertTrue(state.presentedVariants.isEmpty)

        state.longPressKey(labeled: "log")
        var emitted: [String] = []
        state.selectPresentedVariant("logₐ") { emitted.append($0) }
        XCTAssertEqual(emitted, ["logₐ"])
        XCTAssertEqual(state.selectedPage, .functions)

        // Stepping away from Functions page clears open variant state
        state.longPressKey(labeled: "log")
        XCTAssertEqual(state.presentedVariants, ["ln", "logₐ", "log₂"])
        state.handleHorizontalSwipe(translationX: 60)
        XCTAssertEqual(state.selectedPage, .basic)
        XCTAssertTrue(state.presentedVariants.isEmpty)
    }

    // M1 P3-05 Cases 3 & 4 (KeyboardInteractionState layer): Trackpad mode starts, emits movement, suppresses keys/swipes, and exits cleanly
    func testP305TrackpadModeLifecycleSuppressesKeyAndSameTouchSwipeThenRestoresSwipe() {
        var state = KeyboardInteractionState()
        state.selectTab(.functions)
        state.longPressKey(labeled: "sin")
        XCTAssertFalse(state.presentedVariants.isEmpty)
        state.selectTab(.basic)

        var trackpadEvents: [TrackpadEvent] = []
        var emittedKeys: [String] = []

        state.beginTrackpad { trackpadEvents.append($0) }
        XCTAssertTrue(state.isTrackpadActive)
        XCTAssertTrue(state.presentedVariants.isEmpty)

        state.updateTrackpad(dx: -36, dy: 8) { trackpadEvents.append($0) }

        // Key taps and horizontal swipes are ignored while trackpad mode is active
        let key7 = KeyboardPage.basic.pageRows[0][3]
        state.activateKey(key7) { emittedKeys.append($0) }
        state.handleHorizontalSwipe(translationX: -80)
        XCTAssertTrue(emittedKeys.isEmpty)
        XCTAssertEqual(state.selectedPage, .basic)

        state.endTrackpad { trackpadEvents.append($0) }
        XCTAssertFalse(state.isTrackpadActive)
        XCTAssertEqual(trackpadEvents, [.began, .moved(dx: -36, dy: 8), .ended])

        // Same-touch swipe suppression consumes once, then subsequent normal swipe switches page
        XCTAssertTrue(state.consumeSwipeSuppression())
        XCTAssertFalse(state.consumeSwipeSuppression())
        state.handleHorizontalSwipe(translationX: -60)
        XCTAssertEqual(state.selectedPage, .functions)
    }
}
