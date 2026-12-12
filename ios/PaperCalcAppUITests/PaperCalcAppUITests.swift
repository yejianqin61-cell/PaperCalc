import XCTest
import UIKit

@MainActor
private func choosePrecision(_ app: XCUIApplication, menuPath: [String]) {
    let existingDone = app.buttons["完成"]
    if existingDone.exists {
        _ = existingDone.waitForNonExistence(timeout: 5)
    }
    let settings = app.buttons["settings-open"]
    XCTAssertTrue(settings.waitForExistence(timeout: 15))
    settings.tap()
    let precision = app.buttons["calculation-precision"]
    if !precision.waitForExistence(timeout: 3) {
        Thread.sleep(forTimeInterval: 0.4)
        settings.tap()
    }
    XCTAssertTrue(precision.waitForExistence(timeout: 5))
    precision.tap()
    if let firstTitle = menuPath.first, !app.buttons[firstTitle].waitForExistence(timeout: 2) {
        precision.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
    }
    for title in menuPath {
        let option = app.buttons[title]
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        option.tap()
    }
    let done = app.buttons["完成"]
    XCTAssertTrue(done.waitForExistence(timeout: 5))
    done.tap()
    _ = precision.waitForNonExistence(timeout: 5)
    _ = done.waitForNonExistence(timeout: 5)
}

@MainActor
private func openTools(_ app: XCUIApplication) {
    let existingDone = app.buttons["完成"]
    if existingDone.exists {
        _ = existingDone.waitForNonExistence(timeout: 5)
    }
    let tools = app.buttons["advanced-tools-open"]
    XCTAssertTrue(tools.waitForExistence(timeout: 15), "Tools button should appear on main screen")
    tools.tap()
    if !app.buttons["linear-system-open"].waitForExistence(timeout: 3) {
        Thread.sleep(forTimeInterval: 0.4)
        tools.tap()
    }
    XCTAssertTrue(app.buttons["linear-system-open"].waitForExistence(timeout: 5), "Tools page should open")
}

@MainActor
private func dismissFormKeyboard(_ app: XCUIApplication) {
    guard app.keyboards.firstMatch.exists else { return }
    for keyLabel in ["Return", "return", "换行", "完成", "Done"] {
        let key = app.keyboards.buttons[keyLabel]
        if key.exists && key.isHittable {
            key.tap()
            Thread.sleep(forTimeInterval: 0.25)
            if !app.keyboards.firstMatch.exists { return }
        }
    }
    let form = app.collectionViews.firstMatch
    let container = form.exists ? form : app
    let start = container.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
    start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -80)))
    Thread.sleep(forTimeInterval: 0.25)
}

@MainActor
private func revealInForm(_ element: XCUIElement, in app: XCUIApplication) {
    dismissFormKeyboard(app)
    let form = app.collectionViews.firstMatch
    for step in 0..<8 where !(element.exists && element.isHittable) {
        let container = form.exists ? form : app
        let start = container.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
        let dy: CGFloat = step < 5 ? -140 : 180
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: dy)))
        Thread.sleep(forTimeInterval: 0.2)
    }
    XCTAssertTrue(element.waitForExistence(timeout: 5))
}

@MainActor
private func scrollToTool(_ tool: XCUIElement, in app: XCUIApplication) {
    for _ in 0..<6 where !(tool.exists && tool.isHittable) {
        app.scrollViews["tools-scroll"].swipeUp()
    }
    XCTAssertTrue(tool.waitForExistence(timeout: 5))
}

final class PaperCalcAppUITests: XCTestCase {

    @MainActor
    func testGeometricDistributionFromAdvancedTools() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        openTools(app)
        let open = app.buttons["geometric-open"]
        scrollToTool(open, in: app)
        open.tap()
        let trials = app.textFields["geometric-trials"]
        let probability = app.textFields["geometric-probability"]
        XCTAssertTrue(trials.waitForExistence(timeout: 5))
        trials.tap(); trials.typeText("3")
        XCTAssertTrue(probability.waitForExistence(timeout: 5))
        probability.tap(); probability.typeText("1/3")
        let calculate = app.buttons["geometric-calculate"]
        revealInForm(calculate, in: app)
        XCTAssertTrue(calculate.isHittable)
        calculate.tap()
        let result = app.staticTexts["geometric-result"]
        XCTAssertTrue(result.waitForExistence(timeout: 10))
        XCTAssertTrue(result.label.contains("4/27"), "Unexpected result: \(result.label)")
    }

    @MainActor
    func testMissingOperandRepairAndUndo() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        XCTAssertTrue(app.buttons["key-2"].waitForExistence(timeout: 15))
        app.buttons["key-2"].tap()
        app.buttons["key-+"].tap()
        let diagnostic = app.staticTexts["calculation-diagnostic"]
        XCTAssertTrue(diagnostic.waitForExistence(timeout: 5))
        XCTAssertEqual(diagnostic.label, "请补齐算式")
        let repair = app.buttons["diagnostic-fill-one"]
        XCTAssertTrue(repair.waitForExistence(timeout: 5))
        repair.tap()
        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "3")
        XCTAssertFalse(repair.exists)
        app.buttons["撤销"].tap()
        XCTAssertTrue(diagnostic.waitForExistence(timeout: 5))
        XCTAssertEqual(diagnostic.label, "请补齐算式")
        XCTAssertTrue(repair.waitForExistence(timeout: 5))
    }

    @MainActor
    func testOversizedFormulaDisablesDependentTools() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        let openParen = app.buttons["key-("]
        XCTAssertTrue(openParen.waitForExistence(timeout: 15))
        for _ in 0..<64 { openParen.tap() }
        let diagnostic = app.staticTexts["calculation-diagnostic"]
        XCTAssertTrue(diagnostic.waitForExistence(timeout: 5))
        let tooComplex = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "算式过于复杂"), object: diagnostic)
        XCTAssertEqual(XCTWaiter.wait(for: [tooComplex], timeout: 10), .completed)
        openTools(app)
        let factorization = app.buttons["factorization-open"]
        scrollToTool(factorization, in: app)
        XCTAssertFalse(factorization.isEnabled)
        let matrix = app.buttons["matrix-open"]
        scrollToTool(matrix, in: app)
        XCTAssertTrue(matrix.isEnabled)
        let graph = app.buttons["open-graph-demo-button"]
        scrollToTool(graph, in: app)
        XCTAssertFalse(graph.isEnabled)
    }

    @MainActor
    func testDiagnosticLocationUpdatesFormulaAccessibility() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        let one = app.buttons["key-1"]
        XCTAssertTrue(one.waitForExistence(timeout: 15))
        one.tap()
        app.buttons["key-▭/▭"].tap()
        app.buttons["key-0"].tap()
        let diagnostic = app.staticTexts["calculation-diagnostic"]
        XCTAssertTrue(diagnostic.waitForExistence(timeout: 5))
        let zeroDenominator = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "分母不能为零"), object: diagnostic)
        XCTAssertEqual(XCTWaiter.wait(for: [zeroDenominator], timeout: 5), .completed)
        let locate = app.buttons["diagnostic-locate"]
        XCTAssertEqual(locate.label, "定位到算式提示位置")
        locate.tap()
        let editor = app.descendants(matching: .any)["math-editor-view"].firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        let cursorMoved = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value CONTAINS %@", "分母，第1个插入位置"), object: editor)
        XCTAssertEqual(XCTWaiter.wait(for: [cursorMoved], timeout: 5), .completed, "Unexpected cursor location: \(editor.value ?? "nil")")
    }

    @MainActor
    func testKeyboardAccessibilitySelectionAndPinState() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        let basic = app.buttons["tab-基础"]
        let functions = app.buttons["tab-函数"]
        XCTAssertTrue(basic.waitForExistence(timeout: 15))
        XCTAssertTrue(basic.isSelected)
        XCTAssertEqual(app.buttons["key-⌫"].label, "删除")
        XCTAssertEqual(app.buttons["key-AC"].label, "清空")
        XCTAssertEqual(app.buttons["key-▭/▭"].label, "插入分数")
        XCTAssertFalse(functions.isSelected)
        functions.tap()
        XCTAssertTrue(functions.isSelected)
        XCTAssertFalse(basic.isSelected)
        functions.tap()
        XCTAssertEqual(functions.value as? String, "已固定")
        functions.tap()
        XCTAssertNotEqual(functions.value as? String, "已固定")
    }

    @MainActor
    func testWideWindowCanOpenHistorySidebar() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        let history = app.buttons["history-open"]
        XCTAssertTrue(history.waitForExistence(timeout: 15))
        guard UIDevice.current.userInterfaceIdiom == .pad, UIScreen.main.bounds.width >= 800 else {
            throw XCTSkip("需要至少 800 点宽的 iPad 屏幕")
        }
        let device = XCUIDevice.shared
        device.orientation = .portrait
        defer { device.orientation = .portrait }
        let portrait = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            let frame = app.windows.firstMatch.frame
            return frame.height > frame.width
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [portrait], timeout: 10), .completed)
        XCTAssertGreaterThanOrEqual(app.windows.firstMatch.frame.width, 800, "大屏 iPad 上应用窗口应支持宽布局")
        guard app.windows.firstMatch.frame.width >= 800 else { return }
        history.tap()
        let search = app.textFields["history-sidebar-search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["math-editor-view"].firstMatch.exists)
        let portraitWidth = app.windows.firstMatch.frame.width
        device.orientation = .landscapeLeft
        let rotated = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            app.windows.firstMatch.frame.width > portraitWidth + 100
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [rotated], timeout: 10), .completed)
        XCTAssertTrue(search.exists)
        XCTAssertTrue(app.descendants(matching: .any)["math-editor-view"].firstMatch.exists)
        app.buttons["history-sidebar-close"].tap()
        let closed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: search)
        XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 5), .completed)
    }

    @MainActor
    func testHistoryAndAnswerSurviveAppRelaunch() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        XCTAssertTrue(app.buttons["key-1"].waitForExistence(timeout: 15))
        for key in ["key-1", "key-2", "key-3", "key-+", "key-4", "key-5", "key-6", "key-="] {
            app.buttons[key].tap()
        }
        let result = app.staticTexts["calculation-result"]
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        XCTAssertEqual(result.label, "579")

        app.terminate()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        let answer = app.buttons["key-ANS"]
        XCTAssertTrue(answer.waitForExistence(timeout: 15))
        answer.tap()
        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "579")

        app.buttons["history-open"].tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("123+456")
        let formula = app.buttons["history-row"].firstMatch
        XCTAssertTrue(formula.waitForExistence(timeout: 5))
        XCTAssertEqual(formula.label, "123+456 等于 579")
        formula.tap()
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "579")
    }

    @MainActor
    func testNegativePowerWarningKeepsPreviewAndFormulaAccessibility() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        let negative = app.buttons["key-−"]
        XCTAssertTrue(negative.waitForExistence(timeout: 15))
        XCTAssertFalse(app.staticTexts["libbf-demo-result"].exists)
        XCTAssertFalse(app.staticTexts["formula-diagnostic"].exists)
        XCTAssertFalse(app.staticTexts["trackpad-diagnostic"].exists)
        negative.tap()
        app.buttons["key-3"].tap()
        app.buttons["key-x²"].tap()

        let warning = app.staticTexts["calculation-diagnostic"]
        XCTAssertTrue(warning.waitForExistence(timeout: 5))
        XCTAssertEqual(warning.label, "负号在幂外，使用括号可明确底数")
        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "-9")

        let editor = app.descendants(matching: .any)["math-editor-view"].firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        let value = editor.value as? String ?? ""
        XCTAssertTrue(value.contains("幂，底数，3，指数，2"), "Unexpected editor accessibility value: \(value)")
        XCTAssertTrue(value.contains("光标位于主公式"), "Missing cursor location: \(value)")

        app.buttons["key-="].tap()
        let result = app.staticTexts["calculation-result"]
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        XCTAssertEqual(result.label, "-9")
    }

    @MainActor
    func testVectorDotProductFromToolsMenu() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        openTools(app)
        let open = app.buttons["vector-open"]
        scrollToTool(open, in: app)
        open.tap()
        func reveal(_ element: XCUIElement) {
            for _ in 0..<8 where !element.isHittable { app.collectionViews.firstMatch.swipeUp() }
            XCTAssertTrue(element.waitForExistence(timeout: 5))
        }
        for (name, values) in [("A", ["1", "2", "3"]), ("B", ["4", "5", "6"])] {
            for (index, value) in values.enumerated() {
                let field = app.textFields["vector-\(name)-\(index)"]
                reveal(field)
                field.tap()
                field.typeText(value)
            }
        }
        let calculate = app.buttons["vector-calculate"]
        reveal(calculate)
        calculate.tap()
        let result = app.descendants(matching: .any)["vector-result"]
        reveal(result)
        XCTAssertEqual(result.label, "32")
    }

    @MainActor
    func testNaturalLogEquationIntervalSearch() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        let functions = app.buttons["tab-函数"]
        XCTAssertTrue(functions.waitForExistence(timeout: 15))
        functions.tap()
        let log = app.buttons["key-log"]
        XCTAssertTrue(log.waitForExistence(timeout: 5))
        log.press(forDuration: 1)
        let ln = app.buttons["variant-ln"]
        XCTAssertTrue(ln.waitForExistence(timeout: 5))
        ln.tap()
        app.buttons["tab-微积分"].tap()
        app.buttons["key-x"].tap()
        app.buttons["key-→"].tap()
        app.buttons["tab-微积分"].tap()
        app.buttons["key-方程＝"].tap()
        app.buttons["key-1"].tap()
        let open = app.buttons["numeric-equation-open"]
        XCTAssertTrue(open.waitForExistence(timeout: 5))
        open.tap()
        let lower = app.textFields["numeric-equation-lower"]
        let upper = app.textFields["numeric-equation-upper"]
        XCTAssertTrue(lower.waitForExistence(timeout: 5))
        lower.tap(); lower.typeText("1")
        upper.tap(); upper.typeText("4")
        let solve = app.buttons["numeric-equation-solve"]
        revealInForm(solve, in: app)
        XCTAssertTrue(solve.isHittable)
        solve.tap()
        let result = app.staticTexts["numeric-equation-result"]
        revealInForm(result, in: app)
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        XCTAssertTrue(result.label.hasPrefix("x ≈ "))
        if let value = Double(result.label.dropFirst(4)) {
            XCTAssertEqual(value, 2.718281828459045, accuracy: 1e-10)
        } else { XCTFail("unexpected result: \(result.label)") }
    }

    @MainActor
    func testLinearSystemInputsAndPrecisionPersistence() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        choosePrecision(app, menuPath: ["15 位"])
        openTools(app)
        let open = app.buttons["linear-system-open"]
        open.tap()

        for (row, values) in [["3", "0", "1"], ["0", "6", "1"]].enumerated() {
            for (column, value) in values.enumerated() {
                let field = app.textFields["linear-system-\(row)-\(column)"]
                revealInForm(field, in: app)
                field.tap()
                let focused = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hasKeyboardFocus == 1"), object: field)
                if XCTWaiter.wait(for: [focused], timeout: 1.5) != .completed {
                    field.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                    let retryFocus = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hasKeyboardFocus == 1"), object: field)
                    _ = XCTWaiter.wait(for: [retryFocus], timeout: 2.0)
                }
                field.typeText(value)
            }
        }
        let solve = app.buttons["linear-system-solve"]
        revealInForm(solve, in: app)
        solve.tap()
        let result = app.staticTexts["linear-system-result"]
        revealInForm(result, in: app)
        XCTAssertEqual(result.label, "x = 1/3，y = 1/6")
        let format = app.buttons["linear-system-format-toggle"]
        revealInForm(format, in: app)
        format.tap()
        let decimal15 = "x ≈ 0.333333333333333，y ≈ 0.166666666666667"
        let switchedToDecimal = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", decimal15), object: result)
        if XCTWaiter.wait(for: [switchedToDecimal], timeout: 2.0) != .completed {
            format.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            Thread.sleep(forTimeInterval: 0.3)
        }
        XCTAssertEqual(result.label, decimal15)

        app.buttons["完成"].tap()
        choosePrecision(app, menuPath: ["21–30 位", "30 位"])
        openTools(app)
        open.tap()
        revealInForm(result, in: app)
        XCTAssertEqual(result.label, "x ≈ 0.333333333333333333333333333333，y ≈ 0.166666666666666666666666666667")
        revealInForm(format, in: app)
        format.tap()
        let exactText = "x = 1/3，y = 1/6"
        let switchedToExact = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", exactText), object: result)
        if XCTWaiter.wait(for: [switchedToExact], timeout: 2.0) != .completed {
            format.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            Thread.sleep(forTimeInterval: 0.3)
        }
        XCTAssertEqual(result.label, exactText)
    }

    @MainActor
    func testInverseHyperbolicSineLongPressAndResult() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-函数"].waitForExistence(timeout: 15))
        app.buttons["tab-函数"].tap()
        let sine = app.buttons["key-sin"]
        XCTAssertTrue(sine.waitForExistence(timeout: 5))
        sine.press(forDuration: 1.0)
        let inverse = app.buttons["variant-sinh⁻¹"]
        XCTAssertTrue(inverse.waitForExistence(timeout: 5))
        inverse.tap()
        if !app.buttons["key-1"].exists { app.buttons["tab-基础"].tap() }
        XCTAssertTrue(app.buttons["key-1"].waitForExistence(timeout: 5))
        app.buttons["key-1"].tap()
        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "≈0.881373587")
        app.buttons["key-="].tap()
        XCTAssertEqual(app.staticTexts["calculation-result"].label, "≈0.881373587")
    }

    @MainActor
    func testHyperbolicSineLongPressAndResult() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-函数"].waitForExistence(timeout: 15))
        app.buttons["tab-函数"].tap()
        let sine = app.buttons["key-sin"]
        XCTAssertTrue(sine.waitForExistence(timeout: 5))
        sine.press(forDuration: 1.0)
        let hyperbolic = app.buttons["variant-sinh"]
        XCTAssertTrue(hyperbolic.waitForExistence(timeout: 5))
        hyperbolic.tap()
        XCTAssertTrue(app.buttons["key-1"].waitForExistence(timeout: 5))
        app.buttons["key-1"].tap()
        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "≈1.175201194")
        app.buttons["key-="].tap()
        XCTAssertEqual(app.staticTexts["calculation-result"].label, "≈1.175201194")
    }

    @MainActor
    func testInverseSineLongPressAndResult() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-函数"].waitForExistence(timeout: 15))
        app.buttons["tab-函数"].tap()
        let sine = app.buttons["key-sin"]
        XCTAssertTrue(sine.waitForExistence(timeout: 5))
        sine.press(forDuration: 1.0)
        let inverse = app.buttons["variant-sin⁻¹"]
        XCTAssertTrue(inverse.waitForExistence(timeout: 5))
        inverse.tap()
        XCTAssertTrue(app.buttons["key-1"].waitForExistence(timeout: 5))
        app.buttons["key-1"].tap()
        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "≈90")
        app.buttons["key-="].tap()
        XCTAssertEqual(app.staticTexts["calculation-result"].label, "≈90")
    }

    @MainActor
    func testTangentPoleKeyboardInput() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-函数"].waitForExistence(timeout: 15))
        app.buttons["tab-函数"].tap()
        for key in ["tan", "9", "0", "="] {
            let button = app.buttons["key-\(key)"]
            XCTAssertTrue(button.waitForExistence(timeout: 5))
            button.tap()
        }
        XCTAssertEqual(app.staticTexts["calculation-result"].label, "超出实数定义域")
    }

    @MainActor
    func testSineAngleModeKeyboardInput() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-函数"].waitForExistence(timeout: 15))
        app.buttons["tab-函数"].tap()
        for key in ["sin", "9", "0"] {
            let button = app.buttons["key-\(key)"]
            XCTAssertTrue(button.waitForExistence(timeout: 5))
            button.tap()
        }
        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "≈1")
        app.buttons["key-="].tap()
        XCTAssertEqual(app.staticTexts["calculation-result"].label, "≈1")
    }

    @MainActor
    func testArbitraryBaseLogarithmKeyboardInput() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-函数"].waitForExistence(timeout: 15))
        app.buttons["tab-函数"].tap()
        for key in ["logₐ", "2", "→", "8"] {
            let button = app.buttons["key-\(key)"]
            XCTAssertTrue(button.waitForExistence(timeout: 5))
            button.tap()
        }
        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "≈3")
        app.buttons["key-="].tap()
        XCTAssertEqual(app.staticTexts["calculation-result"].label, "≈3")
    }

    @MainActor
    func testCommonLogarithmKeyboardInput() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-函数"].waitForExistence(timeout: 15))
        app.buttons["tab-函数"].tap()
        XCTAssertTrue(app.buttons["key-log"].waitForExistence(timeout: 5))
        app.buttons["key-log"].tap()
        app.buttons["key-1"].tap()
        app.buttons["key-0"].tap()
        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "≈1")
        app.buttons["key-="].tap()
        XCTAssertEqual(app.staticTexts["calculation-result"].label, "≈1")
    }

    @MainActor
    func testLargeFactorialKeyboardInput() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        XCTAssertTrue(app.buttons["key-4"].waitForExistence(timeout: 15))
        for key in ["4", "0", "n!"] { app.buttons["key-\(key)"].tap() }
        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        let expected = "815915283247897734345611269596115894272000000000"
        XCTAssertEqual(preview.label, expected)
        app.buttons["key-="].tap()
        XCTAssertEqual(app.staticTexts["calculation-result"].label, expected)
        XCTAssertTrue(app.scrollViews["calculation-result-scroll"].exists)
    }

    @MainActor
    func testAbsoluteValueKeyboardInput() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        XCTAssertTrue(app.buttons["key-|x|"].waitForExistence(timeout: 15))
        for key in ["|x|", "(−)", "3", "|x|"] {
            app.buttons["key-\(key)"].tap()
        }
        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "3")
        app.buttons["key-="].tap()
        XCTAssertEqual(app.staticTexts["calculation-result"].label, "3")
    }

    @MainActor
    func testFactorialKeyboardInput() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        XCTAssertTrue(app.buttons["key-5"].waitForExistence(timeout: 15))
        app.buttons["key-5"].tap()
        app.buttons["key-n!"].tap()
        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "120")
        app.buttons["key-="].tap()
        XCTAssertEqual(app.staticTexts["calculation-result"].label, "120")
    }

    @MainActor
    func testReciprocalKeyboardInput() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        XCTAssertTrue(app.buttons["key-4"].waitForExistence(timeout: 15))
        app.buttons["key-4"].tap()
        app.buttons["key-x⁻¹"].tap()
        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "1/4")
        app.buttons["key-="].tap()
        XCTAssertEqual(app.staticTexts["calculation-result"].label, "1/4")
    }

    @MainActor
    func testPercentageFractionInput() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        XCTAssertTrue(app.buttons["key-5"].waitForExistence(timeout: 15))
        for key in ["5", "0", "%", "▭/▭", "2"] {
            app.buttons["key-\(key)"].tap()
        }
        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "1/4")
        app.buttons["key-="].tap()
        XCTAssertEqual(app.staticTexts["calculation-result"].label, "1/4")
    }

    @MainActor
    func testPercentageCalculation() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        XCTAssertTrue(app.buttons["key-2"].waitForExistence(timeout: 15))
        for key in ["2", "0", "0", "×", "1", "5", "%"] {
            app.buttons["key-\(key)"].tap()
        }
        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "30")
        app.buttons["key-="].tap()
        XCTAssertEqual(app.staticTexts["calculation-result"].label, "30")
    }

    @MainActor
    func testFractionSquareRootPreviewAndDecimalResult() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        XCTAssertTrue(app.buttons["key-√"].waitForExistence(timeout: 15))
        for key in ["√", "2", "▭/▭", "3"] {
            app.buttons["key-\(key)"].tap()
        }
        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "√(2/3)")
        app.buttons["key-="].tap()
        app.segmentedControls.buttons["小数"].tap()
        XCTAssertEqual(app.staticTexts["calculation-result"].label, "0.8164965809")
    }

    @MainActor
    func testSquareRootPreviewAndDecimalResult() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        XCTAssertTrue(app.buttons["key-√"].waitForExistence(timeout: 15))
        app.buttons["key-√"].tap()
        app.buttons["key-2"].tap()
        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "√2")
        app.buttons["key-="].tap()
        XCTAssertEqual(app.staticTexts["calculation-result"].label, "√2")
        app.segmentedControls.buttons["小数"].tap()
        XCTAssertEqual(app.staticTexts["calculation-result"].label, "1.414213562")
    }

    @MainActor
    func testEqualsDisplaysExactFraction() {
        let app = XCUIApplication()
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
        app.launch()
        XCTAssertTrue(app.buttons["key-1"].waitForExistence(timeout: 15))

        for label in ["1", "▭/▭", "2", "→", "+", "1", "▭/▭", "3"] {
            app.buttons["key-\(label)"].tap()
        }

        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "5/6")
        app.buttons["key-="].tap()

        let result = app.staticTexts["calculation-result"]
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        XCTAssertEqual(result.label, "5/6")

        app.segmentedControls.buttons["小数"].tap()
        XCTAssertEqual(result.label, "0.8333333333")
        choosePrecision(app, menuPath: ["21–30 位", "30 位"])
        XCTAssertEqual(result.label, "0.833333333333333333333333333333")
        app.segmentedControls.buttons["精确值"].tap()
        XCTAssertEqual(result.label, "5/6")

        app.buttons["key-AC"].tap()
        XCTAssertFalse(result.exists)
    }

    func testAppDisplaysLibBFPowerResult() {
        let app = XCUIApplication()
        app.launchArguments = ["--engine-demo"]
        app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
    app.launch()

        let result = app.staticTexts["libbf-demo-result"]
        XCTAssertTrue(result.waitForExistence(timeout: 10))
        XCTAssertEqual(result.label, "1.414213562373095048801688724209698078570")
    }

    func testVerticalSliceThreeOverXPlusOne() async throws {
        let shots = try await runScenario(darkMode: false)
        for (name, data) in shots {
            let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.png")
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }

    func testDarkModeVerticalSlice() async throws {
        let shots = try await runScenario(darkMode: true)
        for (name, data) in shots {
            let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.png")
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }

    func testM2A2ChartFeasibilityCases() async throws {
        let lightShots = try await runGraphFeasibilityScenario(darkMode: false)
        let darkShots = try await runGraphFeasibilityScenario(darkMode: true)
        for (name, data) in (lightShots + darkShots) {
            let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.png")
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }

    func testPhase3KeyboardAndStructuredCells() async throws {
        let shots = try await runPhase3KeyboardAndStructuredCellsScenario()
        for (name, data) in shots {
            let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.png")
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }

    func testPhase3CursorTapAndTrackpadDrag() async throws {
        let shots = try await runPhase3CursorTapAndTrackpadScenario()
        for (name, data) in shots {
            let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.png")
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }
}

@MainActor
private func runScenario(darkMode: Bool) throws -> [(String, Data)] {
    let app = XCUIApplication()
    if darkMode {
        app.launchArguments = ["--dark-mode"]
    }
    app.launchArguments.append("--ui-diagnostics")
    app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
    app.launch()

    let hostOutDir = URL(fileURLWithPath: "/tmp/papercalc-artifacts/simulator", isDirectory: true)
    let sandboxOutDir = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        .appendingPathComponent("papercalc-shots", isDirectory: true)
    try? FileManager.default.createDirectory(at: hostOutDir, withIntermediateDirectories: true)
    try? FileManager.default.createDirectory(at: sandboxOutDir, withIntermediateDirectories: true)

    var captured: [(String, Data)] = []
    func saveShot(_ name: String) {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        try? png.write(to: hostOutDir.appendingPathComponent(name))
        try? png.write(to: sandboxOutDir.appendingPathComponent(name))
        captured.append((name, png))
    }

    let key3 = app.buttons["key-3"]
    XCTAssertTrue(key3.waitForExistence(timeout: 15), "Keyboard key 3 should appear")
    Thread.sleep(forTimeInterval: 0.4)
    if !darkMode {
        saveShot("01-empty-editor.png")
    }

    // Step 1: Tap 3
    key3.tap()
    Thread.sleep(forTimeInterval: 0.35)
    if !darkMode {
        saveShot("02-after-3.png")
    }

    // Step 2: Tap fraction ▭/▭ -> absorbs 3 into numerator, cursor enters empty denominator
    let keyFrac = app.buttons["key-▭/▭"]
    XCTAssertTrue(keyFrac.exists)
    keyFrac.tap()
    Thread.sleep(forTimeInterval: 0.45) // past 150ms absorb animation
    if !darkMode {
        saveShot("03-after-fraction-absorb.png")
    }

    // Step 3: Switch to 变量 tab, tap x -> auto-returns to 基础 tab
    let varTab = app.buttons["tab-变量"]
    XCTAssertTrue(varTab.exists)
    varTab.tap()
    Thread.sleep(forTimeInterval: 0.3)
    if !darkMode {
        saveShot("04-variables-tab.png")
    }

    let keyX = app.buttons["key-x"]
    XCTAssertTrue(keyX.waitForExistence(timeout: 3))
    keyX.tap()
    Thread.sleep(forTimeInterval: 0.35)

    // Verify auto-return to 基础 page (digit 1 is on 基础 page)
    let key1 = app.buttons["key-1"]
    XCTAssertTrue(key1.waitForExistence(timeout: 3), "Should auto-return to basic page after variable tap")

    // Step 4: Tap + then 1 -> denominator becomes x+1
    let keyPlus = app.buttons["key-+"]
    XCTAssertTrue(keyPlus.exists)
    keyPlus.tap()
    Thread.sleep(forTimeInterval: 0.25)

    key1.tap()
    Thread.sleep(forTimeInterval: 0.5)
    saveShot(darkMode ? "06-dark-mode-3-over-x-plus-1.png" : "05-final-3-over-x-plus-1.png")

    // Verify rendered LaTeX and cursor via diagnostic summary
    let preview = app.staticTexts["formula-preview"]
    XCTAssertTrue(preview.waitForExistence(timeout: 3))
    XCTAssertEqual(preview.label, "3/(x+1)")

    let diagnostic = app.staticTexts["formula-diagnostic"]
    if diagnostic.exists {
        XCTAssertEqual(diagnostic.label, #"latex=\frac{3}{x+1}|cursor=0:denominator@3"#)
    }

    return captured
}

@MainActor
private func runGraphFeasibilityScenario(darkMode: Bool) throws -> [(String, Data)] {
    let app = XCUIApplication()
    if darkMode {
        app.launchArguments = ["--dark-mode"]
    }
    app.launchArguments.append("--ui-diagnostics")
    app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
    app.launch()

    let hostOutDir = URL(fileURLWithPath: "/tmp/papercalc-artifacts/simulator", isDirectory: true)
    let sandboxOutDir = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        .appendingPathComponent("papercalc-shots", isDirectory: true)
    try? FileManager.default.createDirectory(at: hostOutDir, withIntermediateDirectories: true)
    try? FileManager.default.createDirectory(at: sandboxOutDir, withIntermediateDirectories: true)

    var captured: [(String, Data)] = []
    func saveShot(_ name: String) {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        try? png.write(to: hostOutDir.appendingPathComponent(name))
        try? png.write(to: sandboxOutDir.appendingPathComponent(name))
        captured.append((name, png))
    }

    openTools(app)
    let openBtn = app.buttons["open-graph-demo-button"]
    scrollToTool(openBtn, in: app)
    openBtn.tap()

    let diag = app.staticTexts["graph-diagnostic"]
    XCTAssertTrue(diag.waitForExistence(timeout: 5), "Graph demo diagnostic label should appear")
    let gestureSurface = app.descendants(matching: .any)["graph-gesture-surface"].firstMatch
    XCTAssertTrue(gestureSurface.waitForExistence(timeout: 5), "Graph gesture surface should appear")
    Thread.sleep(forTimeInterval: 0.45)

    if darkMode {
        let reciprocalBtn = app.buttons["func-reciprocal"]
        XCTAssertTrue(reciprocalBtn.exists)
        reciprocalBtn.tap()
        Thread.sleep(forTimeInterval: 0.45)
        XCTAssertTrue(reciprocalBtn.isSelected)
        XCTAssertFalse(app.buttons["func-quadratic"].isSelected)
        XCTAssertTrue(diag.label.contains("fn=reciprocal"))
        XCTAssertTrue(diag.label.contains("segments=2|f(-1)=-1.00,f(0)=nan,f(1)=1.00"))
        saveShot("a2-07-dark-mode-reciprocal.png")
        return captured
    }

    // Case 1: y = x² − 1 on default viewport [-2, 2] passes through (-1, 0), (0, -1), (1, 0)
    XCTAssertEqual(
        diag.label,
        "fn=quadratic|x=[-2.00,2.00]|y=[-3.20,3.20]|segments=1|f(-1)=0.00,f(0)=-1.00,f(1)=0.00"
    )
    saveShot("a2-01-quadratic-default.png")

    // Case 2: Drag horizontally left -> visible x-domain shifts right in sync; drag right -> shifts left
    let dragStartLeft = gestureSurface.coordinate(withNormalizedOffset: CGVector(dx: 0.78, dy: 0.50))
    let dragEndLeft = gestureSurface.coordinate(withNormalizedOffset: CGVector(dx: 0.28, dy: 0.50))
    dragStartLeft.press(forDuration: 0.08, thenDragTo: dragEndLeft)
    Thread.sleep(forTimeInterval: 0.4)

    guard let afterLeftDrag = parseXDomain(from: diag.label) else {
        XCTFail("Could not parse x domain from \(diag.label)")
        return captured
    }
    XCTAssertGreaterThan(afterLeftDrag.lower, -1.7, "Dragging finger left should shift xMin right")
    XCTAssertGreaterThan(afterLeftDrag.upper, 2.3, "Dragging finger left should shift xMax right")
    saveShot("a2-02-quadratic-dragged.png")

    let dragStartRight = gestureSurface.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.50))
    let dragEndRight = gestureSurface.coordinate(withNormalizedOffset: CGVector(dx: 0.70, dy: 0.50))
    dragStartRight.press(forDuration: 0.08, thenDragTo: dragEndRight)
    Thread.sleep(forTimeInterval: 0.35)
    if let afterRightDrag = parseXDomain(from: diag.label) {
        XCTAssertLessThan(afterRightDrag.lower, afterLeftDrag.lower, "Dragging finger right should shift xMin left")
    }

    // Case 3: Pinch/zoom changes visible range while curve still passes through exact coordinates
    let resetBtn = app.buttons["graph-reset-button"]
    XCTAssertTrue(resetBtn.exists)
    resetBtn.tap()
    Thread.sleep(forTimeInterval: 0.3)

    gestureSurface.pinch(withScale: 1.65, velocity: 1.2)
    Thread.sleep(forTimeInterval: 0.45)
    guard let afterPinch = parseXDomain(from: diag.label) else {
        XCTFail("Could not parse x domain after pinch from \(diag.label)")
        return captured
    }
    XCTAssertLessThan(afterPinch.upper - afterPinch.lower, 3.6, "Pinch zoom-in should narrow visible x span")
    XCTAssertTrue(diag.label.contains("f(-1)=0.00,f(0)=-1.00,f(1)=0.00"))
    saveShot("a2-03-quadratic-pinch-zoomed-in.png")

    resetBtn.tap()
    Thread.sleep(forTimeInterval: 0.25)
    let zoomOutBtn = app.buttons["graph-zoom-out-button"]
    XCTAssertTrue(zoomOutBtn.exists)
    zoomOutBtn.tap()
    Thread.sleep(forTimeInterval: 0.35)
    if let afterZoomOut = parseXDomain(from: diag.label) {
        XCTAssertGreaterThan(afterZoomOut.upper - afterZoomOut.lower, 5.0, "Zoom out should widen visible x span")
    }
    saveShot("a2-04-quadratic-zoomed-out.png")

    // Case 4: y = 1/x across x = 0 breaks cleanly at x = 0
    resetBtn.tap()
    Thread.sleep(forTimeInterval: 0.25)
    let reciprocalBtn = app.buttons["func-reciprocal"]
    XCTAssertTrue(reciprocalBtn.exists)
    reciprocalBtn.tap()
    Thread.sleep(forTimeInterval: 0.45)

    XCTAssertEqual(
        diag.label,
        "fn=reciprocal|x=[-2.00,2.00]|y=[-3.20,3.20]|segments=2|f(-1)=-1.00,f(0)=nan,f(1)=1.00"
    )
    saveShot("a2-05-reciprocal-discontinuity.png")

    // Asymmetric pan across x = 0 still keeps two disjoint branches without vertical jump line
    let panStart = gestureSurface.coordinate(withNormalizedOffset: CGVector(dx: 0.65, dy: 0.50))
    let panEnd = gestureSurface.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.50))
    panStart.press(forDuration: 0.08, thenDragTo: panEnd)
    Thread.sleep(forTimeInterval: 0.4)
    XCTAssertTrue(diag.label.contains("segments=2|f(-1)=-1.00,f(0)=nan,f(1)=1.00"))
    saveShot("a2-06-reciprocal-panned-across-zero.png")

    let closeBtn = app.buttons["close-graph-demo-button"]
    XCTAssertTrue(closeBtn.exists)
    closeBtn.tap()
    XCTAssertTrue(app.buttons["key-3"].waitForExistence(timeout: 5), "Closing graph demo should return to calculator")

    return captured
}

private func parseXDomain(from diagnostic: String) -> (lower: Double, upper: Double)? {
    guard let xRange = diagnostic.range(of: "x=["),
          let endBracket = diagnostic[xRange.upperBound...].firstIndex(of: "]") else {
        return nil
    }
    let slice = diagnostic[xRange.upperBound..<endBracket]
    let parts = slice.split(separator: ",")
    guard parts.count == 2,
          let lower = Double(parts[0]),
          let upper = Double(parts[1]) else {
        return nil
    }
    return (lower, upper)
}

@MainActor
private func runPhase3KeyboardAndStructuredCellsScenario() throws -> [(String, Data)] {
    let app = XCUIApplication()
    app.launchArguments.append("--ui-diagnostics")
    app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
    app.launch()

    let hostOutDir = URL(fileURLWithPath: "/tmp/papercalc-artifacts/simulator", isDirectory: true)
    let sandboxOutDir = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        .appendingPathComponent("papercalc-shots", isDirectory: true)
    try? FileManager.default.createDirectory(at: hostOutDir, withIntermediateDirectories: true)
    try? FileManager.default.createDirectory(at: sandboxOutDir, withIntermediateDirectories: true)

    var captured: [(String, Data)] = []
    func saveShot(_ name: String) {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        try? png.write(to: hostOutDir.appendingPathComponent(name))
        try? png.write(to: sandboxOutDir.appendingPathComponent(name))
        captured.append((name, png))
    }

    func tapKey(_ id: String) {
        let btn = app.buttons[id]
        XCTAssertTrue(btn.waitForExistence(timeout: 3), "Expected button \(id) to exist")
        btn.tap()
        Thread.sleep(forTimeInterval: 0.15)
    }

    func variantButton(_ title: String) -> XCUIElement {
        app.buttons["variant-\(title)"]
    }

    // 1. P3-04 Case 5: DEG / RAD toggle above formula editor
    let angleBtn = app.buttons["angle-unit-button"]
    XCTAssertTrue(angleBtn.waitForExistence(timeout: 15), "DEG/RAD button should appear above editor")
    XCTAssertEqual(angleBtn.label, "角度单位")
    XCTAssertEqual(angleBtn.value as? String, "角度")
    angleBtn.tap()
    Thread.sleep(forTimeInterval: 0.2)
    XCTAssertEqual(angleBtn.value as? String, "弧度")
    saveShot("p3-01-angle-rad-and-tabs.png")
    angleBtn.tap()
    Thread.sleep(forTimeInterval: 0.2)
    XCTAssertEqual(angleBtn.value as? String, "角度")

    for tabTitle in ["基础", "函数", "微积分", "变量"] {
        XCTAssertTrue(app.buttons["tab-\(tabTitle)"].exists, "Tab \(tabTitle) must be visible")
    }
    XCTAssertFalse(app.buttons["tab-矩阵·统计"].exists, "矩阵·统计 tab must be gone")

    let persistentIds = ["key-←", "key-→", "key-ANS", "key-⌫", "key-AC", "key-="]
    for id in persistentIds {
        XCTAssertTrue(app.buttons[id].exists, "Persistent key \(id) must exist on 基础 page")
    }

    tapKey("tab-函数")
    for id in persistentIds {
        XCTAssertTrue(app.buttons[id].exists, "Persistent key \(id) must exist on 函数 page")
    }

    tapKey("tab-微积分")
    XCTAssertTrue(app.buttons["key-∫"].waitForExistence(timeout: 3))
    for id in persistentIds {
        XCTAssertTrue(app.buttons[id].exists, "Persistent key \(id) must exist on 微积分 page")
    }

    let tabBottom = app.buttons["tab-微积分"].frame.maxY
    let opRowTop = app.buttons["key-("].frame.minY
    let emptyBandY = tabBottom + 0.5 * (opRowTop - tabBottom)
    let rootOrigin = app.coordinate(withNormalizedOffset: .zero)
    let leftStart = rootOrigin.withOffset(CGVector(dx: app.frame.width * 0.82, dy: emptyBandY))
    let leftEnd = rootOrigin.withOffset(CGVector(dx: app.frame.width * 0.18, dy: emptyBandY))
    leftStart.press(forDuration: 0.06, thenDragTo: leftEnd)
    XCTAssertTrue(app.buttons["key-A"].waitForExistence(timeout: 3), "Swiping left from 微积分 must reach 变量")
    for id in persistentIds {
        XCTAssertTrue(app.buttons[id].exists, "Persistent key \(id) must exist on 变量 page")
    }
    saveShot("p3-02-swipe-variables-page.png")

    leftEnd.press(forDuration: 0.06, thenDragTo: leftStart)
    XCTAssertTrue(app.buttons["key-∫"].waitForExistence(timeout: 3), "Swiping right from 变量 must return to 微积分")

    // 3. P3-04 Cases 3 & 4 + P3-01 Case 4: Long-press sin & log variants, select logₐ -> input log₂ 8
    let diag = app.staticTexts["formula-diagnostic"]
    XCTAssertTrue(diag.waitForExistence(timeout: 3))

    tapKey("tab-函数")
    let keySin = app.buttons["key-sin"]
    XCTAssertTrue(keySin.waitForExistence(timeout: 3))
    keySin.press(forDuration: 1.0)
    XCTAssertTrue(variantButton("sin⁻¹").waitForExistence(timeout: 4), "sin long-press must show sin⁻¹")
    XCTAssertTrue(variantButton("sinh").exists, "sin long-press must show sinh")
    XCTAssertTrue(variantButton("sinh⁻¹").exists, "sin long-press must show sinh⁻¹")
    saveShot("p3-03-sin-longpress-variants.png")
    variantButton("sin⁻¹").tap()
    XCTAssertTrue(app.buttons["key-7"].waitForExistence(timeout: 5), "Selecting variant should dismiss menu and return to 基础")
    tapKey("key-AC")

    tapKey("tab-函数")
    let keyLog = app.buttons["key-log"]
    XCTAssertTrue(keyLog.waitForExistence(timeout: 3))
    keyLog.press(forDuration: 1.0)
    XCTAssertTrue(variantButton("ln").waitForExistence(timeout: 4), "log long-press must show ln")
    XCTAssertTrue(variantButton("logₐ").exists, "log long-press must show logₐ")
    XCTAssertTrue(variantButton("log₂").exists, "log long-press must show log₂")
    variantButton("logₐ").tap()

    XCTAssertTrue(app.buttons["key-2"].waitForExistence(timeout: 5), "Selecting logₐ variant should dismiss menu and return to 基础")
    XCTAssertTrue(diag.label.contains("log"), "Selecting logₐ variant must insert log structure: \(diag.label)")
    XCTAssertTrue(diag.label.hasSuffix("|cursor=0:base@0"), "Unexpected diagnostic after logₐ: \(diag.label)")
    tapKey("key-2")
    tapKey("key-→")
    XCTAssertTrue(diag.label.hasSuffix("|cursor=0:argument@0"), "Unexpected diagnostic after logₐ right: \(diag.label)")
    tapKey("key-8")
    XCTAssertTrue(diag.label.hasSuffix("|cursor=0:argument@1"), "Unexpected diagnostic after log₂ 8: \(diag.label)")
    saveShot("p3-04-loga-structured-cells.png")

    // 4. P3-01 Cases 1, 2, 3 + nthroot index + abs ghost close
    tapKey("key-AC")
    tapKey("tab-变量")
    tapKey("key-x")
    tapKey("key-xⁿ")
    XCTAssertTrue(diag.label.hasSuffix("|cursor=0:exponent@0"), "Unexpected diagnostic after xⁿ: \(diag.label)")
    tapKey("key-2")
    tapKey("key-→")
    XCTAssertTrue(diag.label.hasSuffix("|cursor=@1"), "Unexpected diagnostic after exiting exponent: \(diag.label)")
    tapKey("key-+")
    tapKey("tab-变量")
    tapKey("key-x")
    tapKey("key-x²")
    XCTAssertTrue(diag.label.hasSuffix("|cursor=@3"), "Unexpected diagnostic after x²: \(diag.label)")
    tapKey("key-+")
    tapKey("key-√")
    XCTAssertTrue(diag.label.hasSuffix("|cursor=4:radicand@0"), "Unexpected diagnostic after √: \(diag.label)")
    tapKey("key-4")
    tapKey("key-→")
    tapKey("key-+")
    tapKey("key-ⁿ√")
    XCTAssertTrue(diag.label.hasSuffix("|cursor=6:radicand@0"), "Unexpected diagnostic after ⁿ√: \(diag.label)")
    tapKey("key-←")
    XCTAssertTrue(diag.label.hasSuffix("|cursor=6:index@0"), "Unexpected diagnostic after ← into nthroot index: \(diag.label)")
    tapKey("key-3")
    tapKey("key-→")
    tapKey("key-8")
    tapKey("key-→")
    tapKey("key-+")
    tapKey("key-|x|")
    XCTAssertTrue(diag.label.hasSuffix("|cursor=8:content@0"), "Unexpected diagnostic after |x|: \(diag.label)")
    tapKey("tab-变量")
    tapKey("key-x")
    tapKey("key-)")
    XCTAssertTrue(diag.label.hasSuffix("|cursor=@9"), "Unexpected diagnostic after closing |x| with ): \(diag.label)")
    saveShot("p3-05-power-radicals-abs.png")

    // 5. P3-01 Cases 5, 6a, 6b: Integral, Sum, and Derivative on 微积分 page
    tapKey("key-AC")
    tapKey("tab-微积分")
    tapKey("key-∫")
    XCTAssertTrue(diag.label.hasSuffix("|cursor=0:lower@0"), "Unexpected diagnostic after ∫: \(diag.label)")
    tapKey("key-0")
    tapKey("key-→")
    XCTAssertTrue(diag.label.hasSuffix("|cursor=0:upper@0"), "Unexpected diagnostic in integral upper: \(diag.label)")
    tapKey("key-1")
    tapKey("key-→")
    XCTAssertTrue(diag.label.hasSuffix("|cursor=0:body@0"), "Unexpected diagnostic in integral body: \(diag.label)")
    tapKey("tab-变量")
    tapKey("key-x")
    XCTAssertTrue(diag.label.hasSuffix("|cursor=0:body@1"), "Unexpected diagnostic after integral body x: \(diag.label)")
    XCTAssertTrue(diag.label.contains("dx"), "Integral rendering should append dx: \(diag.label)")

    tapKey("key-→")
    tapKey("key-+")
    tapKey("tab-微积分")
    tapKey("key-Σ")
    tapKey("key-→")
    tapKey("key-→")
    XCTAssertTrue(diag.label.hasSuffix("|cursor=2:body@0"), "Unexpected diagnostic in sum body: \(diag.label)")
    tapKey("key-1")
    tapKey("key-→")
    tapKey("key-+")
    tapKey("tab-微积分")
    tapKey("key-d/dx")
    XCTAssertTrue(diag.label.hasSuffix("|cursor=4:body@0"), "Unexpected diagnostic in derivative body: \(diag.label)")
    tapKey("tab-变量")
    tapKey("key-x")
    XCTAssertTrue(diag.label.hasSuffix("|cursor=4:body@1"), "Unexpected diagnostic after derivative body x: \(diag.label)")
    saveShot("p3-06-integral-sum-derivative.png")

    return captured
}

@MainActor
private func runPhase3CursorTapAndTrackpadScenario() throws -> [(String, Data)] {
    let app = XCUIApplication()
    app.launchArguments.append("--ui-diagnostics")
    app.launchArguments += ["-PaperCalc.displayPrecision", "10"]
    app.launch()

    let hostOutDir = URL(fileURLWithPath: "/tmp/papercalc-artifacts/simulator", isDirectory: true)
    let sandboxOutDir = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        .appendingPathComponent("papercalc-shots", isDirectory: true)
    try? FileManager.default.createDirectory(at: hostOutDir, withIntermediateDirectories: true)
    try? FileManager.default.createDirectory(at: sandboxOutDir, withIntermediateDirectories: true)

    var captured: [(String, Data)] = []
    func saveShot(_ name: String) {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        try? png.write(to: hostOutDir.appendingPathComponent(name))
        try? png.write(to: sandboxOutDir.appendingPathComponent(name))
        captured.append((name, png))
    }

    func tapKey(_ id: String) {
        let btn = app.buttons[id]
        XCTAssertTrue(btn.waitForExistence(timeout: 3), "Expected button \(id) to exist")
        btn.tap()
        Thread.sleep(forTimeInterval: 0.15)
    }

    func rootCursorPosition(from diagnostic: String) -> Int? {
        guard let marker = diagnostic.range(of: "|cursor=@") else { return nil }
        return Int(diagnostic[marker.upperBound...])
    }

    XCTAssertTrue(app.buttons["key-1"].waitForExistence(timeout: 15), "Keyboard key 1 should appear")
    let diag = app.staticTexts["formula-diagnostic"]
    let trackpadDiag = app.staticTexts["trackpad-diagnostic"]
    XCTAssertTrue(diag.waitForExistence(timeout: 3))
    XCTAssertTrue(trackpadDiag.waitForExistence(timeout: 3))

    // 1. P3-05 Case 1: Tap middle of linear expression 1+2+3 -> cursor moves from end (@5) into interior
    for key in ["key-1", "key-+", "key-2", "key-+", "key-3"] {
        tapKey(key)
    }
    XCTAssertEqual(diag.label, "latex=1+2+3|cursor=@5")

    let editorView = app.descendants(matching: .any)["math-editor-view"].firstMatch
    XCTAssertTrue(editorView.waitForExistence(timeout: 3))
    let tapCoord = editorView.coordinate(withNormalizedOffset: .zero)
        .withOffset(CGVector(dx: 52, dy: editorView.frame.height * 0.5))
    tapCoord.tap()
    Thread.sleep(forTimeInterval: 0.3)

    guard let tappedPos = rootCursorPosition(from: diag.label) else {
        XCTFail("Expected root cursor diagnostic after tap, got: \(diag.label)")
        return captured
    }
    XCTAssertGreaterThan(tappedPos, 0, "Tapped middle of 1+2+3 should sit after first atom: \(diag.label)")
    XCTAssertLessThan(tappedPos, 5, "Tapped middle of 1+2+3 should move cursor before end: \(diag.label)")

    // 2. P3-05 Cases 3 & 4: Long-press keyboard into trackpad mode, drag left to move cursor, release to end trackpad mode
    tapKey("key-AC")
    for key in ["key-1", "key-+", "key-2", "key-+", "key-3", "key-+", "key-4"] {
        tapKey(key)
    }
    XCTAssertEqual(diag.label, "latex=1+2+3+4|cursor=@7")
    XCTAssertEqual(trackpadDiag.label, "keys")

    let key6 = app.buttons["key-6"]
    let key4 = app.buttons["key-4"]
    XCTAssertTrue(key6.exists && key4.exists)
    let startCoord = key6.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
    let endCoord = key4.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5))
    startCoord.press(forDuration: 0.65, thenDragTo: endCoord)
    Thread.sleep(forTimeInterval: 0.35)

    XCTAssertTrue(
        diag.label.hasPrefix("latex=1+2+3+4|cursor=@"),
        "Trackpad long-press + drag must not emit key digit: \(diag.label)"
    )
    XCTAssertTrue(app.buttons["key-7"].exists, "Trackpad drag must not switch away from 基础 page")
    guard let draggedPos = rootCursorPosition(from: diag.label) else {
        XCTFail("Expected root cursor diagnostic after trackpad drag, got: \(diag.label)")
        return captured
    }
    XCTAssertLessThan(draggedPos, 7, "Trackpad left drag should move cursor left from @7: \(diag.label)")
    XCTAssertEqual(trackpadDiag.label, "keys", "Releasing drag must end trackpad mode")
    saveShot("p3-07-cursor-tap-and-trackpad.png")

    // Verify normal typing immediately works after trackpad release
    tapKey("key-9")
    XCTAssertTrue(diag.label.contains("9"), "Normal key tap should work after trackpad mode ends: \(diag.label)")

    return captured
}
