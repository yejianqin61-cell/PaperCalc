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

@MainActor
private func runGraphFeasibilityScenario(darkMode: Bool) throws -> [(String, Data)] {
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

    let openBtn = app.buttons["open-graph-demo-button"]
    XCTAssertTrue(openBtn.waitForExistence(timeout: 15), "Open graph demo button should appear on main screen")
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
