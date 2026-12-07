import XCTest
@testable import PaperCalcUI

final class NumericIntegralWiringTests: XCTestCase {
    func testFractionCellVariableArgumentFromEditor() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run {
            model.toggleAngleUnit()
            for key in ["∫", "0", "→", "2", "→", "sin", "x", "▭/▭", "2", "="] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationResult == "≈0.9193953883" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈0.9193953883") }
    }
    func testDividedVariableArgumentFromEditor() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run {
            model.toggleAngleUnit()
            for key in ["∫", "0", "→", "2", "→", "sin", "x", "÷", "2", "="] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationResult == "≈0.9193953883" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈0.9193953883") }
    }
    func testFractionalTrigonometricArgumentFromEditor() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run {
            model.toggleAngleUnit()
            for key in ["∫", "0", "→", "2", "→", "sin", "1", "÷", "2", "="] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationResult == "≈0.9588510772" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈0.9588510772") }
    }
    func testConstantTrigonometricArgumentFromEditor() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run { for key in ["∫", "0", "→", "2", "→", "sin", "3", "0", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "≈1" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈1") }
    }
    func testConstantPhaseEditorInput() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run {
            model.toggleAngleUnit()
            for key in ["∫", "0", "→", "1", "→", "sin", "x", "+", "1", "="] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationResult == "≈0.9564491424" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈0.9564491424") }
    }
    func testMultipleAngleEditorInput() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run {
            model.toggleAngleUnit()
            for key in ["∫", "0", "→", "1", "→", "sin", "2", "x", "="] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationResult == "≈0.7080734183" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈0.7080734183") }
    }
    func testDegreesAndRadiansUseApproximateResult() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run { for key in ["∫", "0", "→", "1", "→", "sin", "x", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "≈0.008726424738" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "≈0.008726424738")
            model.toggleAngleUnit()
            model.sendKey("=")
        }
        await waitForCalculationState { model.calculationResult == "≈0.4596976941" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈0.4596976941") }
    }
}
