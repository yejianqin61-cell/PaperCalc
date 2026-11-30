import XCTest

final class PaperCalcAppUITests: XCTestCase {

    func testAppDisplaysLibBFPowerResult() {
        let app = XCUIApplication()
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
}

@MainActor
private func runScenario(darkMode: Bool) throws -> [(String, Data)] {
    let app = XCUIApplication()
    if darkMode {
        app.launchArguments = ["--dark-mode"]
    }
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
    XCTAssertEqual(preview.label, #"\frac{3}{x+1}"#)

    let diagnostic = app.staticTexts["formula-diagnostic"]
    if diagnostic.exists {
        XCTAssertEqual(diagnostic.label, #"latex=\frac{3}{x+1}|cursor=0:denominator@3"#)
    }

    return captured
}
