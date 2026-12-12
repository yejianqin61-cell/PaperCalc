import XCTest
import UIKit

@MainActor
private func tapElement(_ element: XCUIElement, pause: TimeInterval = 0.2) {
    XCTAssertTrue(element.waitForExistence(timeout: 10))
    element.tap()
    Thread.sleep(forTimeInterval: pause)
}

@MainActor
private func openToolsCatalog(_ app: XCUIApplication, pause: TimeInterval = 0.4) {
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
    }
    XCTAssertTrue(element.waitForExistence(timeout: 5))
}

@MainActor
private func dismissModalIfPresent(_ app: XCUIApplication, pause: TimeInterval = 0.4) {
    let done = app.buttons["完成"]
    if done.waitForExistence(timeout: 2) && done.isHittable {
        done.tap()
        Thread.sleep(forTimeInterval: pause)
    }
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
        tapElement(matrixOpen, pause: 0.55)
        let calculateMatrix = app.buttons["matrix-calculate"]
        XCTAssertTrue(calculateMatrix.waitForExistence(timeout: 5))
        tapElement(calculateMatrix, pause: 0.55)
        saveBaselineShot("06-tool-matrix.png")
        dismissModalIfPresent(app)

        tapElement(app.buttons["history-open"], pause: 0.55)
        saveBaselineShot("07-history-panel.png")
        if UIDevice.current.userInterfaceIdiom == .pad, app.windows.firstMatch.frame.width >= 800 {
            tapElement(app.buttons["history-open"], pause: 0.4)
        } else {
            dismissModalIfPresent(app)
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
        tapElement(graphOpen, pause: 0.8)
        XCTAssertTrue(app.buttons["close-graph-demo-button"].waitForExistence(timeout: 5))
        saveBaselineShot("08-graph-fullscreen.png")
        tapElement(app.buttons["close-graph-demo-button"], pause: 0.5)

        tapElement(app.buttons["settings-open"], pause: 0.55)
        saveBaselineShot("09-settings.png")
        dismissModalIfPresent(app)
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
        let matrixCalculate = app.buttons["matrix-calculate"]
        if matrixCalculate.waitForExistence(timeout: 5) {
            tapElement(matrixCalculate, pause: 1.5)
        }
        dismissModalIfPresent(app, pause: 0.8)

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

        tapElement(app.buttons["history-open"], pause: 1.2)
        let searchField = app.searchFields.firstMatch
        if searchField.waitForExistence(timeout: 3) && searchField.isHittable {
            searchField.tap()
            searchField.typeText("1/3")
            Thread.sleep(forTimeInterval: 1.2)
        }
        dismissModalIfPresent(app, pause: 0.8)

        tapElement(app.buttons["settings-open"], pause: 1.0)
        let appearancePicker = app.segmentedControls["settings-appearance"]
        if appearancePicker.waitForExistence(timeout: 5) {
            appearancePicker.buttons["深色"].tap()
            Thread.sleep(forTimeInterval: 1.2)
        }
        dismissModalIfPresent(app, pause: 2.0)
    }
}
