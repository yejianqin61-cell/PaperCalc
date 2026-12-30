import XCTest

final class PaperCalcMacUITests: XCTestCase {
    @MainActor
    private func assertText(_ element: XCUIElement, equals text: String, file: StaticString = #filePath, line: UInt = #line) {
        let matches = NSPredicate { _, _ in
            element.exists && (element.value as? String == text || element.label == text)
        }
        let expectation = XCTNSPredicateExpectation(predicate: matches, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 5), .completed, file: file, line: line)
    }

    @MainActor
    func testHardwareKeyboardCalculates() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["key-1"].waitForExistence(timeout: 15))
        app.typeText("1+2")
        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        assertText(preview, equals: "3")
        app.typeKey(.return, modifierFlags: [])
        let result = app.staticTexts["calculation-result"]
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        assertText(result, equals: "3")
    }

    @MainActor
    func testSidebarSearchDoesNotEditFormula() throws {
        let app = XCUIApplication()
        app.launch()
        let history = app.buttons["history-open"]
        XCTAssertTrue(history.waitForExistence(timeout: 15))
        guard app.windows.firstMatch.frame.width >= 800 else { throw XCTSkip("需要至少 800 点宽的窗口") }
        app.typeText("1+2")
        let preview = app.staticTexts["calculation-preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        assertText(preview, equals: "3")
        history.click()
        let search = app.textFields["history-sidebar-search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.click()
        search.typeText("9+8")
        XCTAssertEqual(search.value as? String, "9+8")
        assertText(preview, equals: "3")
        app.buttons["history-sidebar-close"].click()
        XCTAssertTrue(search.waitForNonExistence(timeout: 3))
        app.typeText("4")
        assertText(preview, equals: "25")
    }
}
