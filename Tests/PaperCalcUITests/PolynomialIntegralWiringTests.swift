import XCTest
@testable import PaperCalcUI

final class PolynomialIntegralWiringTests: XCTestCase {
    func testEditorIntegral() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run { for key in ["∫", "0", "→", "1", "→", "x", "x²", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "1/3" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "1/3")
            XCTAssertTrue(model.canToggleCalculationFormat)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "0.3333333333")
            model.setDisplayPrecision(15)
            XCTAssertEqual(model.calculationResult, "0.333333333333333")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "1/3")
        }
    }

    func testIntegralCompletedBeforeSubmissionCanToggle() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run { for key in ["∫", "0", "→", "1", "→", "x", "x²"] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationPreview == "1/3" }
        await MainActor.run {
            XCTAssertEqual(model.calculationPreview, "1/3")
            model.sendKey("=")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "0.3333333333")
        }
    }
}
