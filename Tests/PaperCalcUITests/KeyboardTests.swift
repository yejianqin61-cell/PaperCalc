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

    // M1 P3-04 Case 1: Switching page tabs and horizontal swipes step sequentially through the five PRD page names
    func testP304Case1_SwitchingPageTabsAndSwipingVisitsAllFivePRDPages() {
        let expectedTitles = ["基础", "函数", "微积分", "矩阵·统计", "变量"]
        XCTAssertEqual(KeyboardPage.allCases.map(\.title), expectedTitles)

        var state = KeyboardInteractionState()
        var visitedByTab: [String] = []
        for page in KeyboardPage.allCases {
            state.selectTab(page)
            visitedByTab.append(state.selectedPage.title)
        }
        XCTAssertEqual(visitedByTab, expectedTitles)

        var swipeState = KeyboardInteractionState()
        var visitedBySwipeLeft: [String] = [swipeState.selectedPage.title]
        for _ in 1..<expectedTitles.count {
            swipeState.handleHorizontalSwipe(translationX: -60)
            visitedBySwipeLeft.append(swipeState.selectedPage.title)
        }
        XCTAssertEqual(visitedBySwipeLeft, expectedTitles)

        // Swiping past the last page stays on 变量
        swipeState.handleHorizontalSwipe(translationX: -60)
        XCTAssertEqual(swipeState.selectedPage.title, "变量")

        // Swiping right returns sequentially back to 基础
        var visitedBySwipeRight: [String] = [swipeState.selectedPage.title]
        for _ in 1..<expectedTitles.count {
            swipeState.handleHorizontalSwipe(translationX: 60)
            visitedBySwipeRight.append(swipeState.selectedPage.title)
        }
        XCTAssertEqual(visitedBySwipeRight, Array(expectedTitles.reversed()))
    }

    // M1 P3-04 Case 2: On every page, persistent row keys ← → ANS ⌫ AC = exist at identical slot positions and remain active
    func testP304Case2_PersistentRowExistsAtSameSlotPositionsAcrossAllPages() {
        let expectedPersistentLabels = ["←", "→", "ANS", "⌫", "AC", "="]
        var state = KeyboardInteractionState()

        for page in KeyboardPage.allCases {
            state.selectTab(page)
            XCTAssertEqual(state.visibleRows.count, 6)
            XCTAssertEqual(state.visibleRows[5].map(\.label), expectedPersistentLabels)

            for (col, label) in expectedPersistentLabels.enumerated() {
                XCTAssertEqual(
                    state.slotPosition(forKeyLabel: label),
                    KeyboardSlotPosition(row: 5, column: col),
                    "Key \(label) must stay at row 5 col \(col) on page \(page.title)"
                )
            }
        }

        // Verify persistent keys remain operable even on the M1-dimmed 矩阵·统计 page while page keys stay locked
        state.selectTab(.matrixStats)
        var emitted: [String] = []
        state.activateKey(state.visibleRows[0][0]) { emitted.append($0) }
        XCTAssertTrue(emitted.isEmpty)

        for key in state.visibleRows[5] {
            state.activateKey(key) { emitted.append($0) }
        }
        XCTAssertEqual(emitted, expectedPersistentLabels)
        XCTAssertEqual(state.selectedPage, .matrixStats)
    }

    // M1 P3-04 Case 3: Long-pressing sin on Functions page exposes sin⁻¹, sinh, sinh⁻¹ and selecting emits variant
    func testP304Case3_LongPressingSinExposesAndSelectsVariants() {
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

    // M1 P3-04 Case 4: Long-pressing log exposes ln, logₐ, log₂, maps structured key IDs, and dismisses on page change
    func testP304Case4_LongPressingLogExposesVariantsAndDismissesOnNavigation() {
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

        // Swiping away from Functions page dismisses open variant menu
        state.longPressKey(labeled: "log")
        XCTAssertEqual(state.presentedVariants, ["ln", "logₐ", "log₂"])
        state.handleHorizontalSwipe(translationX: 60)
        XCTAssertEqual(state.selectedPage, .basic)
        XCTAssertTrue(state.presentedVariants.isEmpty)
    }

    // M1 P3-04 Case 5: Tapping DEG/RAD toggles visible angle mode text between DEG and RAD above formula
    func testP304Case5_TappingDegRadTogglesVisibleAngleModeAcrossPages() async {
        let (initialText, afterFirstTap, afterSecondTap, stateChangeCount) = await MainActor.run {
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
        XCTAssertEqual(afterFirstTap, "RAD")
        XCTAssertEqual(afterSecondTap, "DEG")
        XCTAssertEqual(stateChangeCount, 2)

        // Per PRD §5.2 & layout.md §1, DEG/RAD sits above the formula editor rather than occupying a keyboard cell
        for page in KeyboardPage.allCases {
            for key in page.allRows.joined() {
                XCTAssertNotEqual(key.label.uppercased(), "DEG")
                XCTAssertNotEqual(key.label.uppercased(), "RAD")
            }
        }
    }
}
