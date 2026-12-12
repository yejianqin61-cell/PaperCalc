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
    let tools = app.buttons["advanced-tools-open"]
    XCTAssertTrue(tools.waitForExistence(timeout: 15))
    tools.tap()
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
private func dismissModalToMainScreen(_ app: XCUIApplication, pause: TimeInterval = 0.5) {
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
        Thread.sleep(forTimeInterval: pause)
    }
    let mainSettings = app.buttons["settings-open"]
    for _ in 0..<3 where !(mainSettings.exists && mainSettings.isHittable) {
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
    for _ in 0..<4 where !(field.exists && field.isHittable) {
        app.swipeUp()
        Thread.sleep(forTimeInterval: 0.25)
    }
    XCTAssertTrue(field.waitForExistence(timeout: 5))
    field.tap()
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

    let returnButton = app.keyboards.buttons["Return"]
    if returnButton.exists && returnButton.isHittable {
        returnButton.tap()
        Thread.sleep(forTimeInterval: 0.25)
    }

    let calculateMatrix = app.buttons["matrix-calculate"]
    for _ in 0..<5 where !(calculateMatrix.exists && calculateMatrix.isHittable) {
        app.swipeUp()
        Thread.sleep(forTimeInterval: 0.3)
    }
    XCTAssertTrue(calculateMatrix.waitForExistence(timeout: 5))
    calculateMatrix.tap()
    Thread.sleep(forTimeInterval: 0.5)

    let matrixResult = app.otherElements["matrix-result"]
    let matrixResultText = app.staticTexts["matrix-result"]
    for _ in 0..<3 where !(matrixResult.exists || matrixResultText.exists) {
        app.swipeUp()
        Thread.sleep(forTimeInterval: 0.3)
    }
    Thread.sleep(forTimeInterval: pause)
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
        tapElement(app.buttons["key-="], pause: 0.35)
        tapElement(app.buttons["key-AC"])

        tapElement(app.buttons["key-1"])
        tapElement(app.buttons["key-▭/▭"])
        tapElement(app.buttons["key-3"])
        tapElement(app.buttons["key-→"])
        tapElement(app.buttons["key-+"])
        tapElement(app.buttons["key-1"])
        tapElement(app.buttons["key-▭/▭"])
        tapElement(app.buttons["key-6"])
        tapElement(app.buttons["key-="], pause: 0.6)
        let result = app.staticTexts["calculation-result"]
        XCTAssertTrue(result.waitForExistence(timeout: 5))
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
        saveBaselineShot("07-history-panel.png")
        if UIDevice.current.userInterfaceIdiom == .pad, app.windows.firstMatch.frame.width >= 800 {
            tapElement(app.buttons["history-open"], pause: 0.4)
        } else {
            dismissModalToMainScreen(app)
        }

        tapElement(app.buttons["key-AC"])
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

        tapElement(app.buttons["key-AC"], pause: 0.5)
        tapElement(app.buttons["key-1"], pause: 0.35)
        tapElement(app.buttons["key-▭/▭"], pause: 0.35)
        tapElement(app.buttons["key-3"], pause: 0.35)
        tapElement(app.buttons["key-→"], pause: 0.35)
        tapElement(app.buttons["key-+"], pause: 0.35)
        tapElement(app.buttons["key-1"], pause: 0.35)
        tapElement(app.buttons["key-▭/▭"], pause: 0.35)
        tapElement(app.buttons["key-6"], pause: 0.4)
        tapElement(app.buttons["key-="], pause: 1.4)

        let result = app.staticTexts["calculation-result"]
        XCTAssertTrue(result.waitForExistence(timeout: 5))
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

        tapElement(app.buttons["key-AC"], pause: 0.5)
        tapElement(app.buttons["key-√"], pause: 0.4)
        tapElement(app.buttons["key-8"], pause: 0.4)
        tapElement(app.buttons["key-="], pause: 1.4)
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        XCTAssertEqual(result.label, "√8")
        if formatPicker.exists {
            formatPicker.buttons["小数"].tap()
            Thread.sleep(forTimeInterval: 1.2)
            formatPicker.buttons["精确值"].tap()
            Thread.sleep(forTimeInterval: 1.2)
        }

        tapElement(app.buttons["key-AC"], pause: 0.5)
        tapElement(app.buttons["tab-函数"], pause: 0.4)
        tapElement(app.buttons["key-sin"], pause: 0.4)
        tapElement(app.buttons["key-3"], pause: 0.35)
        tapElement(app.buttons["key-0"], pause: 0.35)
        tapElement(app.buttons["key-="], pause: 1.3)
        tapElement(app.buttons["angle-unit-button"], pause: 1.4)
        tapElement(app.buttons["angle-unit-button"], pause: 1.2)

        tapElement(app.buttons["key-AC"], pause: 0.5)
        tapElement(app.buttons["key-3"], pause: 0.4)
        tapElement(app.buttons["key-+"], pause: 1.2)
        XCTAssertTrue(app.staticTexts["calculation-diagnostic"].waitForExistence(timeout: 5))
        tapElement(app.buttons["diagnostic-fill-one"], pause: 1.2)
        XCTAssertEqual(app.staticTexts["calculation-preview"].label, "4")
        tapElement(app.buttons["key-="], pause: 1.2)

        tapElement(app.buttons["key-AC"], pause: 0.5)
        let recent = app.buttons["recent-history-row"].firstMatch
        if recent.waitForExistence(timeout: 3) {
            recent.tap()
            Thread.sleep(forTimeInterval: 1.3)
            tapElement(app.buttons["key-="], pause: 1.0)
        }

        if result.exists && result.isHittable {
            result.press(forDuration: 1.0)
            Thread.sleep(forTimeInterval: 1.0)
            let copyButton = app.buttons["复制"]
            if copyButton.waitForExistence(timeout: 2) && copyButton.isHittable {
                copyButton.tap()
                Thread.sleep(forTimeInterval: 0.8)
            }
        }

        for tab in [app.buttons["tab-函数"], app.buttons["tab-微积分"], app.buttons["tab-变量"], app.buttons["tab-基础"]] {
            tapElement(tab, pause: 1.0)
        }

        tapElement(app.buttons["key-AC"], pause: 0.5)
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
        tapElement(app.buttons["key-="], pause: 1.5)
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

        tapElement(app.buttons["key-AC"], pause: 0.4)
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
}
