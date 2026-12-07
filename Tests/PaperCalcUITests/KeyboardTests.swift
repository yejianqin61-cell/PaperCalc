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
        let key = KeyboardPage.calculus.pageRows[2][0]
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

    // M1 P3-04 Case 1 (model layer): Five PRD tab titles exist; 矩阵·统计 is locked in M1 and skipped by both tab selection and bidirectional swipes
    func testP304Case1_LockedMatrixPageCannotBeEnteredByTabOrSwipeAndSwipeSkipsAcross() {
        let expectedTitles = ["基础", "函数", "微积分", "矩阵·统计", "变量"]
        XCTAssertEqual(KeyboardPage.allCases.map(\.title), expectedTitles)
        XCTAssertEqual(KeyboardPage.allCases.filter(\.isLockedInM1), [.matrixStats])
        XCTAssertEqual(KeyboardInteractionState(selectedPage: .matrixStats).selectedPage, .basic)

        var state = KeyboardInteractionState()
        var visitedByTab: [String] = []
        for page in KeyboardPage.allCases {
            state.selectTab(page)
            visitedByTab.append(state.selectedPage.title)
        }
        XCTAssertEqual(visitedByTab, ["基础", "函数", "微积分", "微积分", "变量"])

        state.selectTab(.matrixStats)
        XCTAssertEqual(state.selectedPage, .variables)

        var swipeState = KeyboardInteractionState()
        var visitedBySwipeLeft: [String] = [swipeState.selectedPage.title]
        for _ in 0..<3 {
            swipeState.handleHorizontalSwipe(translationX: -60)
            visitedBySwipeLeft.append(swipeState.selectedPage.title)
        }
        XCTAssertEqual(visitedBySwipeLeft, ["基础", "函数", "微积分", "变量"])

        // Swiping past the last unlocked page stays on 变量
        swipeState.handleHorizontalSwipe(translationX: -60)
        XCTAssertEqual(swipeState.selectedPage, .variables)

        // Swiping right from 变量 skips 矩阵·统计 directly to 微积分 and returns to 基础
        var visitedBySwipeRight: [String] = [swipeState.selectedPage.title]
        for _ in 0..<3 {
            swipeState.handleHorizontalSwipe(translationX: 60)
            visitedBySwipeRight.append(swipeState.selectedPage.title)
        }
        XCTAssertEqual(visitedBySwipeRight, ["变量", "微积分", "函数", "基础"])

        swipeState.handleHorizontalSwipe(translationX: 60)
        XCTAssertEqual(swipeState.selectedPage, .basic)
    }

    // M1 P3-04 Case 2 (model layer): Persistent row ← → ANS ⌫ AC = occupies identical slots across pages while 矩阵·统计 remains unreachable
    func testP304Case2_PersistentRowExistsAtSameSlotPositionsAcrossReachablePages() {
        let expectedPersistentLabels = ["←", "→", "ANS", "⌫", "AC", "="]
        let unlockedPages: [KeyboardPage] = [.basic, .functions, .calculus, .variables]
        var state = KeyboardInteractionState()

        for page in unlockedPages {
            state.selectTab(page)
            XCTAssertEqual(state.selectedPage, page)
            XCTAssertEqual(state.visibleRows.count, 6)
            XCTAssertEqual(state.visibleRows[5].map(\.label), expectedPersistentLabels)

            for (col, label) in expectedPersistentLabels.enumerated() {
                XCTAssertEqual(
                    state.slotPosition(forKeyLabel: label),
                    KeyboardSlotPosition(row: 5, column: col),
                    "Key \(label) must stay at row 5 col \(col) on page \(page.title)"
                )
            }

            var emitted: [String] = []
            for key in state.visibleRows[5] {
                state.activateKey(key) { emitted.append($0) }
            }
            XCTAssertEqual(emitted, expectedPersistentLabels)
            XCTAssertEqual(state.selectedPage, page)
        }

        state.selectTab(.calculus)
        state.selectTab(.matrixStats)
        XCTAssertEqual(state.selectedPage, .calculus)
        XCTAssertTrue(KeyboardPage.matrixStats.pageRows[0].allSatisfy { $0.category == .lock })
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
