import XCTest
@testable import PaperCalcUI

final class AsyncHyperbolicExponentialTests: XCTestCase {
    func testCompoundHyperbolicCancellationDiscardsLateResult() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { _ in
                try? await Task.sleep(for: .milliseconds(100)); return "stale"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["sinh⁻¹", "1", "→", "+", "1", "="] { model.sendKey(key) }; model.cancelCalculation() }
        try await Task.sleep(for: .milliseconds(130))
        await MainActor.run { XCTAssertNil(model.calculationResult); XCTAssertNil(model.calculationPreview) }
    }

    func testCompoundHyperbolicPreviewAndAngleIndependence() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                try await Task.sleep(for: .milliseconds(30))
                return program == "#1,h,#1,+" ? "1.881373587019543025232609324979792309028" : "0"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["sinh⁻¹", "1", "→", "+", "1", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈1.881373587"); model.toggleAngleUnit(); XCTAssertEqual(model.calculationResult, "≈1.881373587") }
    }

    func testLargeIntegerPowerIsExactAndAsynchronous() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousIntegerPower: { base, exponent in
                try await Task.sleep(for: .milliseconds(30))
                return base == "10" && exponent == 20 ? "100000000000000000000" : "wrong"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["10ˣ", "2", "0", "="] { model.sendKey(key) }; XCTAssertNil(model.calculationResult) }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "100000000000000000000") }
    }

    func testLargeIntegerPowerCancellationRejectsLateResult() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousIntegerPower: { _, _ in
                try? await Task.sleep(for: .milliseconds(100)); return "stale"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["10ˣ", "2", "0", "="] { model.sendKey(key) }; model.cancelCalculation() }
        try await Task.sleep(for: .milliseconds(120))
        await MainActor.run { XCTAssertNil(model.calculationResult); XCTAssertNil(model.calculationPreview) }
    }

    func testSmallIntegerPowerRemainsSynchronous() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, asynchronousIntegerPower: { _, _ in XCTFail("small exact power"); return "" })
            for key in ["2", "xⁿ", "3", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "8")
        }
    }

    func testFractionalPowerPreview() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousRationalPower: { bn, bd, en, ed in
                try await Task.sleep(for: .milliseconds(30))
                return [bn, bd, en, ed] == ["2", "1", "1", "2"] ? "1.414213562373095048801688724209698078570" : "0"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["2", "xⁿ", ".", "5", "="] { model.sendKey(key) }; XCTAssertNil(model.calculationResult) }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈1.414213562") }
    }

    func testNegativeBaseRationalExponentAndZeroNegativeExponent() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousRationalPower: { bn, bd, en, ed in
                try await Task.sleep(for: .milliseconds(20))
                return [bn, bd, en, ed] == ["-2", "1", "1", "3"] ? "-1.259921049894873164767210607278228350570" : "0"
            })
        }
        await MainActor.run { for key in ["(", "(−)", "2", ")", "xⁿ", "1", "▭/▭", "3", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "≈-1.25992105" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈-1.25992105") }
        await MainActor.run {
            let invalid = CalculatorScreenModel(enableAnimation: false, asynchronousRationalPower: { _, _, _, _ in XCTFail("zero to a negative power"); return "" })
            for key in ["0", "xⁿ", "(−)", ".", "5", "="] { invalid.sendKey(key) }
            XCTAssertEqual(invalid.calculationResult, "分母不能为零")
        }
    }

    func testFractionalPowerDomainAndIntegerBypass() async {
        await MainActor.run {
            let invalid = CalculatorScreenModel(enableAnimation: false, asynchronousRationalPower: { _, _, _, _ in XCTFail("invalid domain"); return "" })
            for key in ["(", "(−)", "2", ")", "xⁿ", ".", "5", "="] { invalid.sendKey(key) }
            XCTAssertEqual(invalid.calculationResult, "超出实数定义域")
            let exact = CalculatorScreenModel(enableAnimation: false, asynchronousRationalPower: { _, _, _, _ in XCTFail("exact integer power"); return "" })
            for key in ["2", "xⁿ", "3", "="] { exact.sendKey(key) }
            XCTAssertEqual(exact.calculationResult, "8")
        }
    }

    func testHyperbolicAndExponentialSubmit() async throws {
        let hyperbolic = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousHyperbolic: { name, n, d in
                try await Task.sleep(for: .milliseconds(30))
                return name == "asinh" && n == "1" && d == "1" ? "0.8813735870195430252326093249797923090282" : "0"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["sinh⁻¹", "1", "="] { hyperbolic.sendKey(key) }; XCTAssertNil(hyperbolic.calculationResult) }
        await waitForCalculationState { hyperbolic.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(hyperbolic.calculationResult, "≈0.881373587"); hyperbolic.setDisplayPrecision(20); XCTAssertEqual(hyperbolic.calculationResult, "≈0.88137358701954302523") }
        let exponential = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousExponential: { base10, n, d in
                try await Task.sleep(for: .milliseconds(30))
                return !base10 && n == "1" && d == "1" ? "2.718281828459045235360287471352662497757" : "0"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["eˣ", "1", "="] { exponential.sendKey(key) } }
        await waitForCalculationState { exponential.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(exponential.calculationResult, "≈2.718281828") }
    }

    func testDomainAndExactIntegerBypassBackend() async {
        await MainActor.run {
            let invalid = CalculatorScreenModel(enableAnimation: false, asynchronousHyperbolic: { _, _, _ in XCTFail("invalid domain"); return "" })
            for key in ["tanh⁻¹", "1", "="] { invalid.sendKey(key) }
            XCTAssertEqual(invalid.calculationResult, "超出实数定义域")
            let integer = CalculatorScreenModel(enableAnimation: false, asynchronousExponential: { _, _, _ in XCTFail("exact power"); return "" })
            for key in ["10ˣ", "2", "="] { integer.sendKey(key) }
            XCTAssertEqual(integer.calculationResult, "100")
        }
    }

    func testExplicitHyperbolicCancellationDiscardsLateResult() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousHyperbolic: { _, _, _ in
                try? await Task.sleep(for: .milliseconds(100)); return "0.5"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["sinh", "1", "="] { model.sendKey(key) }; model.cancelCalculation() }
        try await Task.sleep(for: .milliseconds(130))
        await MainActor.run { XCTAssertNil(model.calculationResult); XCTAssertNil(model.calculationPreview); XCTAssertFalse(model.isCalculationLoading) }
    }

    func testTimeoutAndCancellation() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousExponential: { _, _, _ in
                try? await Task.sleep(for: .milliseconds(100)); return "late"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .milliseconds(20)))
        }
        await MainActor.run { for key in ["eˣ", "1", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "计算超时"); model.sendKey("AC"); model.sendKey("2") }
        await waitForCalculationState { model.calculationPreview != nil }
        await MainActor.run { XCTAssertEqual(model.calculationPreview, "2"); XCTAssertNil(model.calculationResult) }
    }
}
