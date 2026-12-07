import XCTest
@testable import PaperCalcUI

final class AsyncLogarithmTests: XCTestCase {
    func testCompoundLogarithmCancellationDiscardsLateResult() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { _ in
                try? await Task.sleep(for: .milliseconds(100)); return "stale"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["ln", "2", "→", "+", "1", "="] { model.sendKey(key) }; model.cancelCalculation() }
        try await Task.sleep(for: .milliseconds(130))
        await MainActor.run { XCTAssertNil(model.calculationResult); XCTAssertNil(model.calculationPreview) }
    }

    func testCompoundLogarithmPreview() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                try await Task.sleep(for: .milliseconds(30))
                return program == "#2,L,#1,+" ? "1.693147180559945309417232121458176568076" : "0"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["ln", "2", "→", "+", "1", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈1.693147181") }
    }

    func testNaturalAndCommonLogarithmsWaitForResult() async throws {
        for (key, expected) in [("ln", "≈0.6931471806"), ("log", "≈0.3010299957")] {
            let model = await MainActor.run {
                CalculatorScreenModel(enableAnimation: false, asynchronousLogarithm: { n, d, base10 in
                    try await Task.sleep(for: .milliseconds(30))
                    guard n == "2", d == "1" else { return "0" }
                    return base10 ? "0.3010299956639811952137388947244930267682" : "0.6931471805599453094172321214581765680755"
                }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
            }
            await MainActor.run { for input in [key, "2", "="] { model.sendKey(input) }; XCTAssertNil(model.calculationResult) }
            await waitForCalculationState { model.calculationResult != nil }
            await MainActor.run { XCTAssertEqual(model.calculationResult, expected) }
        }
    }

    func testArbitraryBaseAndDomain() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousArbitraryLogarithm: { n, d, bn, bd in
                try await Task.sleep(for: .milliseconds(30))
                return [n, d, bn, bd] == ["8", "1", "1", "2"] ? "-3" : "0"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["logₐ", "1", "▭/▭", "2", "→", "→", "8", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈-3") }
        let invalid = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousArbitraryLogarithm: { _, _, _, _ in XCTFail("invalid base"); return "" })
        }
        await MainActor.run { for key in ["logₐ", "1", "→", "8", "="] { invalid.sendKey(key) }; XCTAssertEqual(invalid.calculationResult, "超出实数定义域") }
    }

    func testExplicitCancelAndPrecision() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousLogarithm: { _, _, _ in
                try? await Task.sleep(for: .milliseconds(60)); return "0.6931471805599453094172321214581765680755"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["ln", "2", "="] { model.sendKey(key) }; model.cancelCalculation() }
        try await Task.sleep(for: .milliseconds(80))
        await MainActor.run { XCTAssertNil(model.calculationResult); XCTAssertNil(model.calculationPreview) }
        await MainActor.run { for key in ["AC", "ln", "2", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { model.setDisplayPrecision(20); XCTAssertEqual(model.calculationResult, "≈0.69314718055994530942") }
    }

    func testTimeoutAndCancellationDiscardLateResults() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousLogarithm: { _, _, _ in
                try? await Task.sleep(for: .milliseconds(100)); return "0.693"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .milliseconds(20)))
        }
        await MainActor.run { for key in ["ln", "2", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "计算超时"); model.sendKey("AC"); model.sendKey("2") }
        await waitForCalculationState { model.calculationPreview != nil }
        await MainActor.run { XCTAssertEqual(model.calculationPreview, "2"); XCTAssertNil(model.calculationResult) }
    }
}
