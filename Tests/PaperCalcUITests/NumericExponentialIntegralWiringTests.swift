import XCTest
@testable import PaperCalcUI

final class NumericExponentialIntegralWiringTests: XCTestCase {
    func testExponentialIntegralFromEditor() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run { for key in ["∫", "0", "→", "1", "→", "eˣ", "x", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈1.718281828") }
    }
}
