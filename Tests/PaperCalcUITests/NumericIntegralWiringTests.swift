import XCTest
@testable import PaperCalcUI

final class NumericIntegralWiringTests: XCTestCase {
    func testDegreesAndRadiansUseApproximateResult() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run { for key in ["∫", "0", "→", "1", "→", "sin", "x", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "≈0.008726424738")
            model.toggleAngleUnit()
            model.sendKey("=")
        }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈0.4596976941") }
    }
}
