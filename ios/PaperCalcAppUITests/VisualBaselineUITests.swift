import XCTest
import UIKit

@MainActor
private func tapElement(_ element: XCUIElement, pause: TimeInterval = 0.2) {
    XCTAssertTrue(element.waitForExistence(timeout: 10))
    element.tap()
    Thread.sleep(forTimeInterval: pause)
}

@MainActor
private func openToolsCatalog(_ app: XCUIApplication, pause: TimeInterval = 0.45) {
    let existingDone = app.buttons["完成"]
    if existingDone.exists {
        _ = existingDone.waitForNonExistence(timeout: 5)
    }
    let tools = app.buttons["advanced-tools-open"]
    XCTAssertTrue(tools.waitForExistence(timeout: 15))
    tools.tap()
    if !app.buttons["linear-system-open"].waitForExistence(timeout: 3) {
        Thread.sleep(forTimeInterval: 0.4)
        tools.tap()
    }
    XCTAssertTrue(app.buttons["linear-system-open"].waitForExistence(timeout: 5))
    Thread.sleep(forTimeInterval: pause)
}

@MainActor
private func scrollToolsTo(_ element: XCUIElement, in app: XCUIApplication) {
    for _ in 0..<6 where !(element.exists && element.isHittable) {
        app.scrollViews["tools-scroll"].swipeUp()
        Thread.sleep(forTimeInterval: 0.35)
    }
    XCTAssertTrue(element.waitForExistence(timeout: 5))
}

@MainActor
private func dismissSoftwareKeyboard(_ app: XCUIApplication) {
    guard app.keyboards.firstMatch.exists else { return }
    for label in ["Return", "return", "换行", "完成", "Done"] {
        let button = app.keyboards.buttons[label]
        if button.exists && button.isHittable {
            button.tap()
            Thread.sleep(forTimeInterval: 0.25)
            if !app.keyboards.firstMatch.exists {
                return
            }
        }
    }
    let form = app.collectionViews.firstMatch
    let container = form.exists ? form : app
    let start = container.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
    start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -80)))
    Thread.sleep(forTimeInterval: 0.25)
}

@MainActor
private func isSafelyVisibleInForm(_ element: XCUIElement, in app: XCUIApplication) -> Bool {
    guard element.exists && element.isHittable else { return false }
    let form = app.collectionViews.firstMatch
    let safeTop = (form.exists ? form.frame.minY : 96) + 44
    let formBottom = (form.exists ? form.frame.maxY : app.frame.maxY) - 18
    let visibleBottom = app.keyboards.firstMatch.exists
        ? min(formBottom, app.keyboards.firstMatch.frame.minY - 12)
        : formBottom
    return element.frame.midY >= safeTop && element.frame.midY <= visibleBottom
}

@MainActor
private func revealFormElement(_ element: XCUIElement, in app: XCUIApplication) {
    if isSafelyVisibleInForm(element, in: app) { return }
    dismissSoftwareKeyboard(app)
    if isSafelyVisibleInForm(element, in: app) { return }
    let form = app.collectionViews.firstMatch
    for step in 0..<10 where !isSafelyVisibleInForm(element, in: app) {
        let container = form.exists ? form : app
        let safeTop = (form.exists ? form.frame.minY : 96) + 44
        let formBottom = (form.exists ? form.frame.maxY : app.frame.maxY) - 18
        let dy: CGFloat
        if element.exists {
            if element.frame.midY < safeTop {
                dy = 130
            } else if element.frame.midY > formBottom {
                dy = -130
            } else {
                dy = -100
            }
        } else {
            dy = step < 6 ? -150 : 200
        }
        let start = container.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: dy)))
        Thread.sleep(forTimeInterval: 0.25)
    }
}

@MainActor
private func dismissModalToMainScreen(_ app: XCUIApplication, pause: TimeInterval = 0.5) {
    dismissSoftwareKeyboard(app)
    for label in ["取消", "Cancel", "关闭", "Close"] {
        let cancelSearch = app.buttons[label]
        if cancelSearch.exists && cancelSearch.isHittable {
            cancelSearch.tap()
            Thread.sleep(forTimeInterval: 0.35)
            break
        }
    }
    let done = app.buttons["完成"]
    if done.waitForExistence(timeout: 2) && done.isHittable {
        done.tap()
        _ = done.waitForNonExistence(timeout: 4)
        Thread.sleep(forTimeInterval: pause)
    }
    let mainSettings = app.buttons["settings-open"]
    for _ in 0..<3 where done.exists || !(mainSettings.exists && mainSettings.isHittable) {
        if done.exists && done.isHittable {
            done.tap()
        } else {
            app.swipeDown()
        }
        Thread.sleep(forTimeInterval: 0.45)
    }
}

@MainActor
private func fillTextField(_ field: XCUIElement, text: String, in app: XCUIApplication) {
    revealFormElement(field, in: app)
    XCTAssertTrue(field.waitForExistence(timeout: 5))
    field.tap()
    let focused = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hasKeyboardFocus == 1"), object: field)
    if XCTWaiter.wait(for: [focused], timeout: 1.5) != .completed {
        revealFormElement(field, in: app)
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let retryFocus = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hasKeyboardFocus == 1"), object: field)
        _ = XCTWaiter.wait(for: [retryFocus], timeout: 2.0)
    }
    field.typeText(text)
}

@MainActor
private func computeSampleMatrix(_ app: XCUIApplication, pause: TimeInterval) {
    let firstCell = app.textFields["matrix-A-0-0"]
    if !firstCell.waitForExistence(timeout: 4) {
        let matrixOpen = app.buttons["matrix-open"]
        if matrixOpen.exists && matrixOpen.isHittable {
            matrixOpen.tap()
            Thread.sleep(forTimeInterval: 0.6)
        }
    }
    XCTAssertTrue(firstCell.waitForExistence(timeout: 8))

    fillTextField(app.textFields["matrix-A-0-0"], text: "1", in: app)
    fillTextField(app.textFields["matrix-A-0-1"], text: "2", in: app)
    fillTextField(app.textFields["matrix-A-1-0"], text: "3", in: app)
    fillTextField(app.textFields["matrix-A-1-1"], text: "4", in: app)

    fillTextField(app.textFields["matrix-B-0-0"], text: "5", in: app)
    fillTextField(app.textFields["matrix-B-0-1"], text: "6", in: app)
    fillTextField(app.textFields["matrix-B-1-0"], text: "7", in: app)
    fillTextField(app.textFields["matrix-B-1-1"], text: "8", in: app)

    dismissSoftwareKeyboard(app)

    let calculateMatrix = app.buttons["matrix-calculate"]
    revealFormElement(calculateMatrix, in: app)
    XCTAssertTrue(calculateMatrix.waitForExistence(timeout: 5))
    calculateMatrix.tap()
    Thread.sleep(forTimeInterval: 0.45)

    let matrixResult = app.staticTexts["matrix-result"]
    revealFormElement(matrixResult, in: app)
    XCTAssertTrue(matrixResult.waitForExistence(timeout: 8))
    Thread.sleep(forTimeInterval: pause)
}

@MainActor
private func clearEditor(_ app: XCUIApplication, pause: TimeInterval = 0.35) {
    let clearButton = app.buttons["key-AC"]
    XCTAssertTrue(clearButton.waitForExistence(timeout: 10))
    clearButton.tap()
    Thread.sleep(forTimeInterval: pause)
    if app.staticTexts["calculation-result"].exists
        || app.staticTexts["calculation-preview"].exists
        || app.staticTexts["formula-preview"].exists
        || app.staticTexts["calculation-diagnostic"].exists {
        clearButton.tap()
        Thread.sleep(forTimeInterval: pause)
    }
}

@MainActor
private func tapEqualsForResult(_ app: XCUIApplication, pause: TimeInterval) -> XCUIElement {
    let equalsButton = app.buttons["key-="]
    XCTAssertTrue(equalsButton.waitForExistence(timeout: 10))
    equalsButton.tap()
    let result = app.staticTexts["calculation-result"]
    if !result.waitForExistence(timeout: 4) {
        equalsButton.tap()
    }
    XCTAssertTrue(result.waitForExistence(timeout: 6))
    Thread.sleep(forTimeInterval: pause)
    return result
}

final class VisualBaselineUITests: XCTestCase {
    static let expectedShotNames: [String] = [
        "01-home-fraction-result.png",
        "02-keyboard-functions.png",
        "03-keyboard-calculus.png",
        "04-keyboard-variables.png",
        "05-tools-catalog.png",
        "06-tool-matrix.png",
        "07-history-panel.png",
        "08-graph-fullscreen.png",
        "09-settings.png"
    ]

    @MainActor
    private func saveBaselineShot(_ name: String) {
        let envDir = ProcessInfo.processInfo.environment["PAPERCALC_SHOT_DIR"]
        let hostDir = URL(
            fileURLWithPath: envDir ?? "/tmp/papercalc-artifacts/visual-baseline",
            isDirectory: true
        )
        let sandboxDir = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent("papercalc-shots", isDirectory: true)
        try? FileManager.default.createDirectory(at: hostDir, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: sandboxDir, withIntermediateDirectories: true)
        let data = XCUIScreen.main.screenshot().pngRepresentation
        try? data.write(to: hostDir.appendingPathComponent(name))
        try? data.write(to: sandboxDir.appendingPathComponent(name))
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.png")
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testVisualBaselineScreenshots() {
        let app = XCUIApplication()
        app.launchArguments += ["--clean-demo", "-PaperCalc.displayPrecision", "10"]
        if ProcessInfo.processInfo.environment["PAPERCALC_APPEARANCE"] == "dark" {
            app.launchArguments.append("--dark-mode")
        }
        app.launch()

        XCTAssertTrue(app.buttons["key-1"].waitForExistence(timeout: 15))
        tapElement(app.buttons["key-2"])
        tapElement(app.buttons["key-×"])
        tapElement(app.buttons["key-3"])
        _ = tapEqualsForResult(app, pause: 0.35)
        clearEditor(app)

        tapElement(app.buttons["key-1"])
        tapElement(app.buttons["key-▭/▭"])
        tapElement(app.buttons["key-3"])
        tapElement(app.buttons["key-→"])
        tapElement(app.buttons["key-+"])
        tapElement(app.buttons["key-1"])
        tapElement(app.buttons["key-▭/▭"])
        tapElement(app.buttons["key-6"])
        let result = tapEqualsForResult(app, pause: 0.6)
        XCTAssertEqual(result.label, "1/2")
        saveBaselineShot("01-home-fraction-result.png")

        tapElement(app.buttons["tab-函数"], pause: 0.45)
        saveBaselineShot("02-keyboard-functions.png")

        tapElement(app.buttons["tab-微积分"], pause: 0.45)
        saveBaselineShot("03-keyboard-calculus.png")

        tapElement(app.buttons["tab-变量"], pause: 0.45)
        saveBaselineShot("04-keyboard-variables.png")
        tapElement(app.buttons["tab-基础"], pause: 0.35)

        openToolsCatalog(app, pause: 0.55)
        saveBaselineShot("05-tools-catalog.png")

        let matrixOpen = app.buttons["matrix-open"]
        scrollToolsTo(matrixOpen, in: app)
        tapElement(matrixOpen, pause: 0.65)
        computeSampleMatrix(app, pause: 0.55)
        saveBaselineShot("06-tool-matrix.png")
        dismissModalToMainScreen(app)

        tapElement(app.buttons["history-open"], pause: 0.65)
        XCTAssertTrue(app.buttons["history-row"].firstMatch.waitForExistence(timeout: 5))
        saveBaselineShot("07-history-panel.png")
        let sidebarClose = app.buttons["history-sidebar-close"]
        if sidebarClose.waitForExistence(timeout: 1) && sidebarClose.isHittable {
            tapElement(sidebarClose, pause: 0.4)
        } else {
            dismissModalToMainScreen(app)
        }

        clearEditor(app)
        tapElement(app.buttons["tab-变量"])
        tapElement(app.buttons["key-x"])
        tapElement(app.buttons["key-xⁿ"])
        tapElement(app.buttons["key-3"])
        tapElement(app.buttons["key-→"])
        tapElement(app.buttons["key-−"])
        tapElement(app.buttons["key-3"])
        tapElement(app.buttons["tab-变量"])
        tapElement(app.buttons["key-x"], pause: 0.4)
        openToolsCatalog(app)
        let graphOpen = app.buttons["open-graph-demo-button"]
        scrollToolsTo(graphOpen, in: app)
        tapElement(graphOpen, pause: 0.85)
        XCTAssertTrue(app.buttons["close-graph-demo-button"].waitForExistence(timeout: 5))
        saveBaselineShot("08-graph-fullscreen.png")
        tapElement(app.buttons["close-graph-demo-button"], pause: 0.5)

        tapElement(app.buttons["settings-open"], pause: 0.55)
        saveBaselineShot("09-settings.png")
        dismissModalToMainScreen(app)
    }

    @MainActor
    func testVisualWalkthroughRecording() {
        let app = XCUIApplication()
        app.launchArguments += ["--clean-demo", "-PaperCalc.displayPrecision", "10"]
        app.launch()

        XCTAssertTrue(app.buttons["key-3"].waitForExistence(timeout: 15))
        Thread.sleep(forTimeInterval: 1.2)

        tapElement(app.buttons["key-3"], pause: 0.45)
        tapElement(app.buttons["key-▭/▭"], pause: 0.55)
        tapElement(app.buttons["tab-变量"], pause: 0.35)
        tapElement(app.buttons["key-x"], pause: 0.4)
        tapElement(app.buttons["key-+"], pause: 0.4)
        tapElement(app.buttons["key-1"], pause: 1.5)

        clearEditor(app, pause: 0.5)
        tapElement(app.buttons["key-1"], pause: 0.35)
        tapElement(app.buttons["key-▭/▭"], pause: 0.35)
        tapElement(app.buttons["key-3"], pause: 0.35)
        tapElement(app.buttons["key-→"], pause: 0.35)
        tapElement(app.buttons["key-+"], pause: 0.35)
        tapElement(app.buttons["key-1"], pause: 0.35)
        tapElement(app.buttons["key-▭/▭"], pause: 0.35)
        tapElement(app.buttons["key-6"], pause: 0.4)
        let result = tapEqualsForResult(app, pause: 1.4)
        XCTAssertEqual(result.label, "1/2")
        let formatPicker = app.segmentedControls["calculation-format-toggle"]
        if formatPicker.waitForExistence(timeout: 3) {
            formatPicker.buttons["小数"].tap()
            Thread.sleep(forTimeInterval: 1.2)
            XCTAssertEqual(result.label, "0.5")
            formatPicker.buttons["精确值"].tap()
            Thread.sleep(forTimeInterval: 1.2)
            XCTAssertEqual(result.label, "1/2")
        }

        clearEditor(app, pause: 0.5)
        tapElement(app.buttons["key-√"], pause: 0.4)
        tapElement(app.buttons["key-8"], pause: 0.4)
        _ = tapEqualsForResult(app, pause: 1.4)
        XCTAssertEqual(result.label, "√8")
        if formatPicker.exists {
            formatPicker.buttons["小数"].tap()
            Thread.sleep(forTimeInterval: 1.2)
            formatPicker.buttons["精确值"].tap()
            Thread.sleep(forTimeInterval: 1.2)
        }

        clearEditor(app, pause: 0.5)
        tapElement(app.buttons["tab-函数"], pause: 0.4)
        tapElement(app.buttons["key-sin"], pause: 0.4)
        tapElement(app.buttons["key-3"], pause: 0.35)
        tapElement(app.buttons["key-0"], pause: 0.35)
        _ = tapEqualsForResult(app, pause: 1.3)
        tapElement(app.buttons["angle-unit-button"], pause: 1.4)
        tapElement(app.buttons["angle-unit-button"], pause: 1.2)

        clearEditor(app, pause: 0.5)
        tapElement(app.buttons["key-3"], pause: 0.4)
        tapElement(app.buttons["key-+"], pause: 1.2)
        XCTAssertTrue(app.staticTexts["calculation-diagnostic"].waitForExistence(timeout: 5))
        tapElement(app.buttons["diagnostic-fill-one"], pause: 1.2)
        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertEqual(preview.label, "4")
        _ = tapEqualsForResult(app, pause: 1.2)

        clearEditor(app, pause: 0.5)
        let recent = app.buttons["recent-history-row"].firstMatch
        if recent.waitForExistence(timeout: 3) {
            recent.tap()
            Thread.sleep(forTimeInterval: 1.3)
            _ = tapEqualsForResult(app, pause: 1.0)
        }

        if result.exists && result.isHittable {
            result.press(forDuration: 1.0)
            Thread.sleep(forTimeInterval: 1.0)
            let copyButton = app.buttons["复制"]
            if copyButton.waitForExistence(timeout: 4) && copyButton.isHittable {
                copyButton.tap()
                Thread.sleep(forTimeInterval: 0.8)
            } else if !app.buttons["tab-函数"].isHittable {
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.1)).tap()
                Thread.sleep(forTimeInterval: 0.5)
            }
        }

        for tab in [app.buttons["tab-函数"], app.buttons["tab-微积分"], app.buttons["tab-变量"], app.buttons["tab-基础"]] {
            tapElement(tab, pause: 1.0)
        }

        clearEditor(app, pause: 0.5)
        tapElement(app.buttons["tab-微积分"], pause: 0.35)
        tapElement(app.buttons["key-x"], pause: 0.35)
        tapElement(app.buttons["key-x²"], pause: 0.35)
        tapElement(app.buttons["key-−"], pause: 0.35)
        tapElement(app.buttons["key-5"], pause: 0.35)
        tapElement(app.buttons["tab-微积分"], pause: 0.35)
        tapElement(app.buttons["key-x"], pause: 0.35)
        tapElement(app.buttons["key-+"], pause: 0.35)
        tapElement(app.buttons["key-6"], pause: 0.35)
        tapElement(app.buttons["tab-微积分"], pause: 0.35)
        tapElement(app.buttons["key-方程＝"], pause: 0.35)
        tapElement(app.buttons["key-0"], pause: 0.4)
        _ = tapEqualsForResult(app, pause: 1.5)
        let explanation = app.buttons["equation-explanation"]
        if explanation.waitForExistence(timeout: 3) && explanation.isHittable {
            explanation.tap()
            Thread.sleep(forTimeInterval: 1.6)
        }

        openToolsCatalog(app, pause: 1.0)
        let matrixOpen = app.buttons["matrix-open"]
        scrollToolsTo(matrixOpen, in: app)
        tapElement(matrixOpen, pause: 0.8)
        computeSampleMatrix(app, pause: 1.6)
        dismissModalToMainScreen(app, pause: 0.8)

        clearEditor(app, pause: 0.4)
        tapElement(app.buttons["tab-变量"], pause: 0.35)
        tapElement(app.buttons["key-x"], pause: 0.35)
        tapElement(app.buttons["key-xⁿ"], pause: 0.35)
        tapElement(app.buttons["key-3"], pause: 0.35)
        tapElement(app.buttons["key-→"], pause: 0.35)
        tapElement(app.buttons["key-−"], pause: 0.35)
        tapElement(app.buttons["key-3"], pause: 0.35)
        tapElement(app.buttons["tab-变量"], pause: 0.35)
        tapElement(app.buttons["key-x"], pause: 0.6)
        openToolsCatalog(app, pause: 0.6)
        let graphOpen = app.buttons["open-graph-demo-button"]
        scrollToolsTo(graphOpen, in: app)
        tapElement(graphOpen, pause: 1.4)
        if app.buttons["graph-zoom-in-button"].waitForExistence(timeout: 5) {
            tapElement(app.buttons["graph-zoom-in-button"], pause: 1.2)
            tapElement(app.buttons["graph-reset-button"], pause: 1.2)
        }
        tapElement(app.buttons["close-graph-demo-button"], pause: 0.8)

        tapElement(app.buttons["history-open"], pause: 1.5)
        XCTAssertTrue(app.buttons["history-row"].firstMatch.waitForExistence(timeout: 5))
        let searchField = app.searchFields.firstMatch
        if searchField.waitForExistence(timeout: 3) && searchField.isHittable {
            searchField.tap()
            searchField.typeText("1/3")
            Thread.sleep(forTimeInterval: 1.3)
        }
        dismissModalToMainScreen(app, pause: 0.8)

        tapElement(app.buttons["settings-open"], pause: 1.0)
        let appearancePicker = app.segmentedControls["settings-appearance"]
        if appearancePicker.waitForExistence(timeout: 5) {
            appearancePicker.buttons["深色"].tap()
            Thread.sleep(forTimeInterval: 1.2)
        }
        dismissModalToMainScreen(app, pause: 2.2)
    }

    @MainActor
    private func recordShowcaseTimestamp(_ fileName: String) {
        let dir = ProcessInfo.processInfo.environment["PAPERCALC_SHOWCASE_DIR"] ?? "/tmp/papercalc-showcase"
        let url = URL(fileURLWithPath: dir, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        let stamp = String(format: "%.3f\n", Date().timeIntervalSince1970)
        try? stamp.write(to: url.appendingPathComponent(fileName), atomically: true, encoding: .utf8)
    }

    @MainActor
    private func saveShowcaseFrame(_ name: String) {
        let dir = ProcessInfo.processInfo.environment["PAPERCALC_SHOWCASE_DIR"] ?? "/tmp/papercalc-showcase"
        let framesDir = URL(fileURLWithPath: dir, isDirectory: true).appendingPathComponent("frames", isDirectory: true)
        try? FileManager.default.createDirectory(at: framesDir, withIntermediateDirectories: true)
        let data = XCUIScreen.main.screenshot().pngRepresentation
        try? data.write(to: framesDir.appendingPathComponent(name))
    }

    @MainActor
    func testShowcaseRecording() {
        let app = XCUIApplication()
        app.launchArguments += ["--clean-demo", "-PaperCalc.displayPrecision", "10"]
        app.launch()

        XCTAssertTrue(app.buttons["key-3"].waitForExistence(timeout: 15))
        recordShowcaseTimestamp("ui-ready-epoch.txt")
        Thread.sleep(forTimeInterval: 1.0)

        tapElement(app.buttons["key-3"], pause: 0.3)
        tapElement(app.buttons["key-▭/▭"], pause: 0.45)
        tapElement(app.buttons["tab-变量"], pause: 0.25)
        tapElement(app.buttons["key-x"], pause: 0.25)
        tapElement(app.buttons["key-+"], pause: 0.25)
        tapElement(app.buttons["key-1"], pause: 0.9)

        clearEditor(app, pause: 0.3)
        tapElement(app.buttons["key-1"], pause: 0.2)
        tapElement(app.buttons["key-▭/▭"], pause: 0.2)
        tapElement(app.buttons["key-3"], pause: 0.2)
        tapElement(app.buttons["key-→"], pause: 0.2)
        tapElement(app.buttons["key-+"], pause: 0.2)
        tapElement(app.buttons["key-1"], pause: 0.2)
        tapElement(app.buttons["key-▭/▭"], pause: 0.2)
        tapElement(app.buttons["key-6"], pause: 0.25)
        let result = tapEqualsForResult(app, pause: 0.9)
        XCTAssertEqual(result.label, "1/2")
        saveShowcaseFrame("showcase-01-home-recent.png")

        let formatPicker = app.segmentedControls["calculation-format-toggle"]
        if formatPicker.waitForExistence(timeout: 3) {
            formatPicker.buttons["小数"].tap()
            Thread.sleep(forTimeInterval: 0.8)
            XCTAssertEqual(result.label, "0.5")
            formatPicker.buttons["精确值"].tap()
            Thread.sleep(forTimeInterval: 0.7)
        }

        clearEditor(app, pause: 0.3)
        tapElement(app.buttons["key-√"], pause: 0.25)
        tapElement(app.buttons["key-8"], pause: 0.25)
        _ = tapEqualsForResult(app, pause: 0.8)
        XCTAssertEqual(result.label, "√8")
        if formatPicker.exists {
            formatPicker.buttons["小数"].tap()
            Thread.sleep(forTimeInterval: 0.8)
            formatPicker.buttons["精确值"].tap()
            Thread.sleep(forTimeInterval: 0.6)
        }

        clearEditor(app, pause: 0.3)
        tapElement(app.buttons["key-3"], pause: 0.25)
        tapElement(app.buttons["key-+"], pause: 0.85)
        XCTAssertTrue(app.staticTexts["calculation-diagnostic"].waitForExistence(timeout: 5))
        tapElement(app.buttons["diagnostic-fill-one"], pause: 0.8)
        _ = tapEqualsForResult(app, pause: 0.7)

        clearEditor(app, pause: 0.3)
        tapElement(app.buttons["tab-微积分"], pause: 0.2)
        tapElement(app.buttons["key-x"], pause: 0.2)
        tapElement(app.buttons["key-x²"], pause: 0.2)
        tapElement(app.buttons["key-−"], pause: 0.2)
        tapElement(app.buttons["key-5"], pause: 0.2)
        tapElement(app.buttons["tab-微积分"], pause: 0.2)
        tapElement(app.buttons["key-x"], pause: 0.2)
        tapElement(app.buttons["key-+"], pause: 0.2)
        tapElement(app.buttons["key-6"], pause: 0.2)
        tapElement(app.buttons["tab-微积分"], pause: 0.2)
        tapElement(app.buttons["key-方程＝"], pause: 0.2)
        tapElement(app.buttons["key-0"], pause: 0.25)
        _ = tapEqualsForResult(app, pause: 0.9)
        let explanation = app.buttons["equation-explanation"]
        if explanation.waitForExistence(timeout: 3) && explanation.isHittable {
            explanation.tap()
            Thread.sleep(forTimeInterval: 1.2)
        }
        saveShowcaseFrame("showcase-02-equation-steps.png")

        openToolsCatalog(app, pause: 0.7)
        saveShowcaseFrame("showcase-02b-tools-badges.png")
        let matrixOpen = app.buttons["matrix-open"]
        scrollToolsTo(matrixOpen, in: app)
        tapElement(matrixOpen, pause: 0.5)
        computeSampleMatrix(app, pause: 1.0)
        saveShowcaseFrame("showcase-03-matrix-grid.png")
        dismissModalToMainScreen(app, pause: 0.5)

        clearEditor(app, pause: 0.3)
        tapElement(app.buttons["tab-变量"], pause: 0.2)
        tapElement(app.buttons["key-x"], pause: 0.2)
        tapElement(app.buttons["key-xⁿ"], pause: 0.2)
        tapElement(app.buttons["key-3"], pause: 0.2)
        tapElement(app.buttons["key-→"], pause: 0.2)
        tapElement(app.buttons["key-−"], pause: 0.2)
        tapElement(app.buttons["key-3"], pause: 0.2)
        tapElement(app.buttons["tab-变量"], pause: 0.2)
        tapElement(app.buttons["key-x"], pause: 0.35)
        openToolsCatalog(app, pause: 0.45)
        let graphOpen = app.buttons["open-graph-demo-button"]
        scrollToolsTo(graphOpen, in: app)
        tapElement(graphOpen, pause: 1.1)
        saveShowcaseFrame("showcase-04-graph-clean.png")
        if app.buttons["graph-zoom-in-button"].waitForExistence(timeout: 5) {
            tapElement(app.buttons["graph-zoom-in-button"], pause: 0.8)
            tapElement(app.buttons["graph-reset-button"], pause: 0.8)
        }
        tapElement(app.buttons["close-graph-demo-button"], pause: 0.5)

        tapElement(app.buttons["history-open"], pause: 1.0)
        XCTAssertTrue(app.buttons["history-row"].firstMatch.waitForExistence(timeout: 5))
        saveShowcaseFrame("showcase-05-history-compact.png")
        dismissModalToMainScreen(app, pause: 0.5)

        let recent = app.buttons["recent-history-row"].firstMatch
        if recent.waitForExistence(timeout: 3) {
            recent.tap()
            Thread.sleep(forTimeInterval: 0.7)
            _ = tapEqualsForResult(app, pause: 0.7)
        }

        tapElement(app.buttons["settings-open"], pause: 0.7)
        let appearancePicker = app.segmentedControls["settings-appearance"]
        if appearancePicker.waitForExistence(timeout: 5) {
            appearancePicker.buttons["深色"].tap()
            Thread.sleep(forTimeInterval: 0.8)
        }
        dismissModalToMainScreen(app, pause: 1.5)
        saveShowcaseFrame("showcase-06-home-dark.png")
        recordShowcaseTimestamp("ui-end-epoch.txt")
    }
}
