import MathEditorCore
import XCTest
@testable import PaperCalcUI

final class AsyncTrigonometricTests: XCTestCase {
    func testIgnoredDecimalDoesNotRestartRunningCalculation() async throws {
        actor Counter {
            private(set) var calls = 0
            func increment() { calls += 1 }
        }
        let counter = Counter()
        let started = expectation(description: "calculation started")
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousTrigonometric: { _, _, _, _ in
                await counter.increment()
                started.fulfill()
                try await Task.sleep(for: .milliseconds(70))
                return "0.1"
            })
        }
        await MainActor.run { for key in ["sin", ".", "5", "="] { model.sendKey(key) } }
        await fulfillment(of: [started], timeout: 2)
        await MainActor.run { model.sendKey(".") }
        try await Task.sleep(for: .milliseconds(120))
        let count = await counter.calls
        XCTAssertEqual(count, 1)
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈0.1") }
    }
    func testApproximateDisplayRoundingAndPrecisionChanges() async throws {
        let examples: [(String, String, String)] = [
            ("9.9999999995", "≈10", "≈9.9999999995"),
            ("9.9999999995e-7", "≈0.000001", "≈9.9999999995e-7"),
            ("-1.23456789055", "≈-1.234567891", "≈-1.23456789055"),
            ("12345678905", "≈1.234567891e+10", "≈12345678905")
        ]
        for (raw, tenDigits, twentyDigits) in examples {
            let model = await MainActor.run {
                CalculatorScreenModel(enableAnimation: false, asynchronousTrigonometric: { _, _, _, _ in raw })
            }
            await MainActor.run { for key in ["sin", "1", "="] { model.sendKey(key) } }
            await waitForCalculationState { model.calculationResult != nil }
            await MainActor.run {
                XCTAssertEqual(model.calculationResult, tenDigits, raw)
                model.setDisplayPrecision(20)
                XCTAssertEqual(model.calculationResult, twentyDigits, raw)
                model.setDisplayPrecision(10)
                XCTAssertEqual(model.calculationResult, tenDigits, raw)
            }
        }
    }
    func testLargeIntegerWithInverseTrigFallsBackToApproximateProgram() async throws {
        let started = expectation(description: "mixed approximate program")
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false,
                asynchronousExactIntegerProgram: { _ in XCTFail("inverse trig must not use integer program"); return "0" },
                asynchronousApproximateProgram: { program in
                    XCTAssertEqual(program, "#9223372036854775808,#1,K,+")
                    started.fulfill()
                    return "9223372036854775853"
                })
        }
        let snapshot = EditorSnapshot(expression: [.number("9223372036854775808"), .operatorSymbol("+"), .function("atan", [.number("1")], close: .real)], cursor: Cursor())
        let entry = CalculationHistoryEntry(snapshot: snapshot, formulaText: "large+atan(1)", result: "", angleUnit: "DEG", displayPrecision: 10)
        await MainActor.run { model.restoreHistory(entry); model.sendKey("=") }
        await fulfillment(of: [started], timeout: 2)
        try await Task.sleep(for: .milliseconds(80))
        await MainActor.run { XCTAssertTrue(model.calculationResult?.hasPrefix("≈") == true) }
    }

    func testCompoundInverseModeSwitchDiscardsOldResult() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                if program == "#.5,I,#1,+" { try? await Task.sleep(for: .milliseconds(100)); return "31" }
                try await Task.sleep(for: .milliseconds(30))
                return program == "#.5,i,#1,+" ? "1.523598775598298873077107230546583814033" : "0"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["sin⁻¹", ".", "5", "→", "+", "1"] { model.sendKey(key) }; model.toggleAngleUnit() }
        await waitForCalculationState { model.calculationPreview != nil }
        await MainActor.run { XCTAssertEqual(model.calculationPreview, "≈1.523598776") }
    }

    func testNestedTrigonometryRecalculatesWhenModeChanges() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                try await Task.sleep(for: .milliseconds(20))
                return program == "#1,s,S,#1,+" ? "1.917317275978108" : "1.13210745"
            })
        }
        await MainActor.run { for key in ["√", "sin", "1", "→", "→", "+", "1"] { model.sendKey(key) }; model.toggleAngleUnit() }
        await waitForCalculationState { model.calculationPreview == "≈1.917317276" }
        await MainActor.run { XCTAssertEqual(model.calculationPreview, "≈1.917317276") }
    }

    func testCompoundModeChangeRejectsOldResult() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                if program == "#1,u,#1,+" { try? await Task.sleep(for: .milliseconds(100)); return "1.0174524064372835" }
                try await Task.sleep(for: .milliseconds(30))
                return program == "#1,s,#1,+" ? "1.8414709848078965" : "0"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["sin", "1", "→", "+", "1"] { model.sendKey(key) }; model.toggleAngleUnit() }
        await waitForCalculationState { model.calculationPreview != nil }
        await MainActor.run { XCTAssertEqual(model.calculationPreview, "≈1.841470985") }
    }

    func testPendingEqualsAndPrecision() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousTrigonometric: { name, n, d, degrees in
                try await Task.sleep(for: .milliseconds(50))
                return name == "sin" && n == "1" && d == "1" && degrees
                    ? "0.01745240643728351281941897851631619247225" : "0"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["sin", "1", "="] { model.sendKey(key) }; XCTAssertNil(model.calculationResult) }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "≈0.01745240644")
            model.setDisplayPrecision(20)
            XCTAssertEqual(model.calculationResult, "≈0.017452406437283512819")
        }
    }

    func testAngleChangeRejectsOldResult() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousTrigonometric: { _, _, _, degrees in
                if degrees { try? await Task.sleep(for: .milliseconds(100)); return "0.0174524064372835" }
                try await Task.sleep(for: .milliseconds(30)); return "0.8414709848078965"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["sin", "1"] { model.sendKey(key) }; model.toggleAngleUnit() }
        await waitForCalculationState { model.calculationPreview != nil }
        await MainActor.run { XCTAssertEqual(model.calculationPreview, "≈0.8414709848") }
    }

    func testCancellationAndInputReplacementIgnoreLateResult() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousTrigonometric: { _, _, _, _ in
                try? await Task.sleep(for: .milliseconds(100)); return "0.5"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["sin", "1", "="] { model.sendKey(key) }; model.cancelCalculation() }
        try await Task.sleep(for: .milliseconds(30))
        await MainActor.run { XCTAssertNil(model.calculationPreview); XCTAssertNil(model.calculationResult) }
        await MainActor.run { model.sendKey("AC"); model.sendKey("2") }
        await waitForCalculationState { model.calculationPreview != nil }
        await MainActor.run { XCTAssertEqual(model.calculationPreview, "2"); XCTAssertNil(model.calculationResult) }
    }

    func testInvalidDomainAndTimeout() async throws {
        let invalid = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousTrigonometric: { _, _, _, _ in
                XCTFail("out of domain")
                return "0"
            })
        }
        await MainActor.run {
            for key in ["sin⁻¹", "2", "="] { invalid.sendKey(key) }
            XCTAssertEqual(invalid.calculationResult, "超出实数定义域")
        }
        let timeout = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousTrigonometric: { _, _, _, _ in
                try? await Task.sleep(for: .milliseconds(100)); return "late"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .milliseconds(20)))
        }
        await MainActor.run { for key in ["sin", "1", "="] { timeout.sendKey(key) } }
        await waitForCalculationState { timeout.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(timeout.calculationResult, "计算超时") }
    }
}
