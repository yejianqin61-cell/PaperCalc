import XCTest
@testable import PaperCalcUI

final class CalculatorLayoutTests: XCTestCase {
    func testSidebarOnlyAppearsInWideRequestedLayout() {
        XCTAssertEqual(CalculatorLayout.historySidebarWidth(availableWidth: 799, requested: true), 0)
        XCTAssertEqual(CalculatorLayout.historySidebarWidth(availableWidth: 800, requested: false), 0)
        XCTAssertEqual(CalculatorLayout.historySidebarWidth(availableWidth: 800, requested: true), 280, accuracy: 0.001)
        XCTAssertEqual(CalculatorLayout.historySidebarWidth(availableWidth: 1200, requested: true), 320)
        XCTAssertEqual(CalculatorLayout.historySidebarWidth(availableWidth: .nan, requested: true), 0)
    }
}
