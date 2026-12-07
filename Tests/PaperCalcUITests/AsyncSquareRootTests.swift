import XCTest
@testable import PaperCalcUI
import MathEditorCore

final class AsyncSquareRootTests: XCTestCase {
    func testCompoundPercentagePreview() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                try await Task.sleep(for: .milliseconds(20))
                return program == "#2,S,#50,#100,/,*" ? "0.7071067811865475244008443621048490392848" : "0"
            })
        }
        await MainActor.run { for key in ["√", "2", "→", "×", "5", "0", "%", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈0.7071067812") }
    }

    func testCompoundFactorialCancellationDiscardsLateResult() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { _ in
                try? await Task.sleep(for: .milliseconds(100)); return "stale"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["√", "2", "→", "+", "5", "n!", "="] { model.sendKey(key) }; model.cancelCalculation() }
        try await Task.sleep(for: .milliseconds(130))
        await MainActor.run { XCTAssertNil(model.calculationResult); XCTAssertNil(model.calculationPreview) }
    }

    func testCompoundFactorialPreview() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                try await Task.sleep(for: .milliseconds(30))
                return program == "#2,S,#5,F,+" ? "121.4142135623730950488016887242096980786" : "0"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["√", "2", "→", "+", "5", "n!", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈121.4142136") }
    }

    func testCompoundNthRootCancellationDiscardsLateResult() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { _ in
                try? await Task.sleep(for: .milliseconds(100)); return "stale"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["ⁿ√", "←", "3", "→", "2", "→", "+", "1", "="] { model.sendKey(key) }; model.cancelCalculation() }
        try await Task.sleep(for: .milliseconds(130))
        await MainActor.run { XCTAssertNil(model.calculationResult); XCTAssertNil(model.calculationPreview) }
    }

    func testCompoundNthRootPreview() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                try await Task.sleep(for: .milliseconds(30))
                return program == "#3,#2,R,#1,+" ? "2.259921049894873164767210607278228350570" : "0"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["ⁿ√", "←", "3", "→", "2", "→", "+", "1", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈2.25992105") }
    }

    func testExactPiMultipleTogglesAndMixedExpressionRemainsApproximate() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                try await Task.sleep(for: .milliseconds(30))
                if program == "#2,p,*" { return "6.283185307179586476925286766559005768394" }
                if program == "p,#1,+" { return "4.141592653589793238462643383279502884197" }
                return "0"
            })
        }
        await MainActor.run { for key in ["2", "π", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "2π")
            XCTAssertTrue(model.canToggleCalculationFormat)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "6.283185307")
            model.setDisplayPrecision(20)
            XCTAssertEqual(model.calculationResult, "6.2831853071795864769")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "2π")
            for key in ["AC", "π", "+", "1", "="] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationResult == "≈4.1415926535897932385" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈4.1415926535897932385") }
    }

    func testPiFractionTogglesToDecimal() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                try await Task.sleep(for: .milliseconds(20))
                return program == "p,#2,/" ? "1.570796326794896619231321691639751442099" : "3.141592653589793238462643383279502884197"
            })
        }
        await MainActor.run { for key in ["π", "÷", "2", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "π/2"); model.toggleCalculationFormat(); XCTAssertEqual(model.calculationResult, "1.570796327") }
    }

    func testPiCancellationIsExactZero() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { _ in "0" })
            for key in ["π", "−", "π", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "0")
            XCTAssertFalse(model.canToggleCalculationFormat)
        }
    }

    func testPiRequestCancellationDiscardsLateResult() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { _ in
                try? await Task.sleep(for: .milliseconds(100)); return "stale"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["π", "=", "AC", "2"] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(130))
        await MainActor.run { XCTAssertNil(model.calculationResult); XCTAssertEqual(model.calculationPreview, "2") }
    }

    func testPiKeyboardAndCompositePreview() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                try await Task.sleep(for: .milliseconds(30))
                return program == "#2,p,*,E,+" ? "9.001467135638631712285574237911668266152" : "0"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["2", "π", "+", "e", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈9.001467136") }
    }

    func testCompoundUnknownFailureAndStaleFailure() async throws {
        enum BackendFailure: Error { case other }
        let unknown = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { _ in
                try await Task.sleep(for: .milliseconds(20)); throw BackendFailure.other
            })
        }
        await MainActor.run { for key in ["√", "2", "→", "+", "1", "="] { unknown.sendKey(key) } }
        await waitForCalculationState { unknown.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(unknown.calculationResult, "无法计算") }
        let stale = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { _ in
                try? await Task.sleep(for: .milliseconds(100)); throw ExactCalculation.Failure.undefined
            })
        }
        await MainActor.run { for key in ["√", "2", "→", "+", "1", "=", "AC", "2"] { stale.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(130))
        await MainActor.run { XCTAssertNil(stale.calculationResult); XCTAssertEqual(stale.calculationPreview, "2") }
    }

    func testCompoundFailureShowsSpecificErrorAndRepeatsOnEquals() async throws {
        for (failure, expected) in [(ExactCalculation.Failure.divisionByZero, "分母不能为零"), (.undefined, "超出实数定义域"), (.outOfRange, "计算超出范围")] {
            let model = await MainActor.run {
                CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { _ in
                    try await Task.sleep(for: .milliseconds(20)); throw failure
                })
            }
            await MainActor.run { for key in ["√", "2", "→", "+", "1", "="] { model.sendKey(key) } }
            await waitForCalculationState { model.calculationResult != nil }
            await MainActor.run { XCTAssertEqual(model.calculationResult, expected); model.sendKey("="); XCTAssertEqual(model.calculationResult, expected) }
        }
    }

    func testCompoundPowerCancellationIgnoresLateResult() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { _ in
                try? await Task.sleep(for: .milliseconds(100)); return "stale"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["2", "xⁿ", ".", "5", "→", "+", "1", "="] { model.sendKey(key) }; model.cancelCalculation() }
        try await Task.sleep(for: .milliseconds(130))
        await MainActor.run { XCTAssertNil(model.calculationResult); XCTAssertNil(model.calculationPreview) }
    }

    func testCompoundPowerPreview() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                try await Task.sleep(for: .milliseconds(30))
                return program == "#2,#.5,P,#1,+" ? "2.414213562373095048801688724209698078570" : "0"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["2", "xⁿ", ".", "5", "→", "+", "1", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈2.414213562") }
    }

    func testCompoundRootCancellationDiscardsLateResult() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { _ in
                try? await Task.sleep(for: .milliseconds(100)); return "stale"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run {
            for key in ["√", "2", "→", "+", "1", "="] { model.sendKey(key) }
            model.sendKey("AC")
            model.sendKey("2")
        }
        await waitForCalculationState { model.calculationPreview != nil }
        await MainActor.run { XCTAssertEqual(model.calculationPreview, "2"); XCTAssertNil(model.calculationResult) }
    }

    func testCompoundRootUsesBackgroundApproximation() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                try await Task.sleep(for: .milliseconds(30))
                return program == "#2,S,#1,+" ? "2.414213562373095048801688724209698078570" : "0"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["√", "2", "→", "+", "1", "="] { model.sendKey(key) }; XCTAssertNil(model.calculationResult) }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈2.414213562") }
    }

    func testNthRootNegativeDomainAndExactBypass() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousNthRoot: { n, d, index in
                try await Task.sleep(for: .milliseconds(20))
                return n == "-2" && d == "1" && index == 3 ? "-1.259921049894873164767210607278228350570" : "0"
            })
        }
        await MainActor.run { for key in ["ⁿ√", "←", "3", "→", "(−)", "2", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "3√(-2)"); model.toggleCalculationFormat(); XCTAssertEqual(model.calculationResult, "-1.25992105") }
        await MainActor.run {
            let invalid = CalculatorScreenModel(enableAnimation: false, asynchronousNthRoot: { _, _, _ in XCTFail("invalid root"); return "" })
            for key in ["ⁿ√", "←", "2", "→", "(−)", "2", "="] { invalid.sendKey(key) }
            XCTAssertEqual(invalid.calculationResult, "超出实数定义域")
            let exact = CalculatorScreenModel(enableAnimation: false, asynchronousNthRoot: { _, _, _ in XCTFail("exact root"); return "" })
            for key in ["ⁿ√", "←", "3", "→", "8", "="] { exact.sendKey(key) }
            XCTAssertEqual(exact.calculationResult, "2")
        }
    }

    func testNthRootPreviewAndToggle() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousNthRoot: { n, d, index in
                try await Task.sleep(for: .milliseconds(30))
                return n == "2" && d == "1" && index == 3 ? "1.259921049894873164767210607278228350570" : "0"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["ⁿ√", "←", "3", "→", "2", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "3√(2)"); model.toggleCalculationFormat(); XCTAssertEqual(model.calculationResult, "1.25992105") }
    }

    func testIntegerRootWaitsAndTogglesFormat() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousSquareRoot: { n, d in
                try await Task.sleep(for: .milliseconds(30))
                return n == "2" && d == "1" ? "1.414213562373095048801688724209698078570" : "0"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["√", "2", "="] { model.sendKey(key) }; XCTAssertNil(model.calculationResult) }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "√2")
            XCTAssertTrue(model.canToggleCalculationFormat)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "1.414213562")
            model.setDisplayPrecision(20)
            XCTAssertEqual(model.calculationResult, "1.4142135623730950488")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "√2")
        }
    }

    func testFractionRootAndExactSquares() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousSquareRoot: { n, d in
                try await Task.sleep(for: .milliseconds(30))
                return n == "2" && d == "3" ? "0.8164965809277260327324280249019637973219" : "0"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["√", "2", "▭/▭", "3", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "√(2/3)"); model.toggleCalculationFormat(); XCTAssertEqual(model.calculationResult, "0.8164965809") }
        let exact = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousSquareRoot: { _, _ in XCTFail("exact square"); return "" })
        }
        await MainActor.run { for key in ["√", "4", "="] { exact.sendKey(key) }; XCTAssertEqual(exact.calculationResult, "2") }
    }

    func testExplicitCancellationAndNegativeDomain() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousSquareRoot: { _, _ in
                try? await Task.sleep(for: .milliseconds(100)); return "late"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["√", "2", "="] { model.sendKey(key) }; model.cancelCalculation() }
        try await Task.sleep(for: .milliseconds(130))
        await MainActor.run { XCTAssertNil(model.calculationResult); XCTAssertNil(model.calculationPreview) }
        let negative = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousSquareRoot: { _, _ in XCTFail("negative radicand"); return "" })
        }
        await MainActor.run { for key in ["√", "(−)", "2", "="] { negative.sendKey(key) }; XCTAssertEqual(negative.calculationResult, "超出实数定义域") }
    }

    func testTimeoutAndCancelledRootDoNotPublish() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousSquareRoot: { _, _ in
                try? await Task.sleep(for: .milliseconds(100)); return "late"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .milliseconds(20)))
        }
        await MainActor.run { for key in ["√", "2", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "计算超时"); model.sendKey("AC"); model.sendKey("2") }
        await waitForCalculationState { model.calculationPreview != nil }
        await MainActor.run { XCTAssertEqual(model.calculationPreview, "2"); XCTAssertNil(model.calculationResult) }
    }
}
