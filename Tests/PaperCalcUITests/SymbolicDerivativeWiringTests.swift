import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class SymbolicDerivativeWiringTests: XCTestCase {
    func testInverseTangentExplanationThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { _, _ in "180/(pi*(1 + x**2))" })
        }
        await MainActor.run { for key in ["d/dx", "tan⁻¹", "x", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "180/(pi*(1 + x**2))" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "180/(pi*(1 + x**2))")
            XCTAssertTrue(model.derivativeExplanation?.last?.contains("角度制") == true)
        }
    }
    func testHyperbolicTangentExplanationThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { _, _ in "1 - tanh(x)**2" })
        }
        await MainActor.run { for key in ["d/dx", "tanh", "x", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "1 - tanh(x)**2" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "1 - tanh(x)**2")
            XCTAssertTrue(model.derivativeExplanation?.contains(where: { $0.contains("双曲恒等式") }) == true)
        }
    }
    func testTwoDigitTrigonometricPowerExplanationThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { _, _ in
                "(1/18)*x**9*pi*cos((1/180)*x**10*pi)"
            })
        }
        await MainActor.run { for key in ["d/dx", "sin", "x", "xⁿ", "1", "0", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "(1/18)*x**9*pi*cos((1/180)*x**10*pi)" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "(1/18)*x**9*pi*cos((1/180)*x**10*pi)")
            XCTAssertTrue(model.derivativeExplanation?.contains(where: { $0.contains("幂法则") }) == true)
        }
    }
    func testCubicSineExplanationThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { _, _ in
                "(1/60)*x**2*pi*cos((1/180)*x**3*pi)"
            })
        }
        await MainActor.run { for key in ["d/dx", "sin", "x", "xⁿ", "3", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "(1/60)*x**2*pi*cos((1/180)*x**3*pi)" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "(1/60)*x**2*pi*cos((1/180)*x**3*pi)")
            XCTAssertTrue(model.derivativeExplanation?.contains(where: { $0.contains("幂法则") }) == true)
        }
    }
    func testSquareSineExplanationThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { _, _ in
                "(1/90)*x*pi*cos((1/180)*x**2*pi)"
            })
        }
        await MainActor.run { for key in ["d/dx", "sin", "x", "x²", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "(1/90)*x*pi*cos((1/180)*x**2*pi)" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "(1/90)*x*pi*cos((1/180)*x**2*pi)")
            XCTAssertTrue(model.derivativeExplanation?.contains(where: { $0.contains("幂法则") }) == true)
        }
    }
    func testNegativeUnitCosineExplanationThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { _, _ in
                "(-1/180)*pi*sin((1/180)*x*pi)"
            })
        }
        await MainActor.run { for key in ["d/dx", "cos", "(−)", "x", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "(-1/180)*pi*sin((1/180)*x*pi)" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "(-1/180)*pi*sin((1/180)*x*pi)")
            XCTAssertTrue(model.derivativeExplanation?.contains(where: { $0.contains("奇函数") }) == true)
        }
    }
    func testNegativeLinearSineExplanationThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { _, _ in
                "(-1/90)*pi*cos((1/90)*x*pi)"
            })
        }
        await MainActor.run { for key in ["d/dx", "sin", "(−)", "2", "x", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "(-1/90)*pi*cos((1/90)*x*pi)" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "(-1/90)*pi*cos((1/90)*x*pi)")
            XCTAssertTrue(model.derivativeExplanation?.contains(where: { $0.contains("偶函数") }) == true)
        }
    }
    func testLinearSineExplanationThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { _, _ in
                "(1/90)*pi*cos((1/90)*x*pi)"
            })
        }
        await MainActor.run { for key in ["d/dx", "sin", "2", "x", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "(1/90)*pi*cos((1/90)*x*pi)" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "(1/90)*pi*cos((1/90)*x*pi)")
            XCTAssertEqual(model.derivativeExplanation?.count, 3)
            XCTAssertTrue(model.derivativeExplanation?.first?.contains("角度制") == true)
        }
    }
    func testIntegerBaseExponentialExplanationThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, _ in
                expression == "(2^x)" ? "2**x*log(2)" : "unexpected"
            })
        }
        await MainActor.run { for key in ["d/dx", "2", "xⁿ", "x", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "2**x*log(2)" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "2**x*log(2)")
            XCTAssertEqual(model.derivativeExplanation?.count, 2)
            XCTAssertTrue(model.derivativeExplanation?.last?.contains("ln(2)") == true)
        }
    }
    func testConstantFirstQuadraticExplanationsThroughEditor() async throws {
        for (function, expression, result) in [
            ("ln", "log((12+(x^2)))", "2*x/(12 + x**2)"),
            ("√", "((12+(x^2))^(1/2))", "x/sqrt(12 + x**2)")
        ] {
            let model = await MainActor.run {
                CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { actual, _ in
                    actual == expression ? result : "unexpected"
                })
            }
            await MainActor.run {
                for key in ["d/dx", function, "1", "2", "+", "x", "x²", "="] { model.sendKey(key) }
            }
            try await Task.sleep(for: .milliseconds(80))
            await MainActor.run {
                XCTAssertEqual(model.calculationResult, result)
                XCTAssertTrue(model.derivativeExplanation?.first?.contains("加法交换律") == true)
                model.sendKey("AC")
                XCTAssertNil(model.derivativeExplanation)
                for key in ["d/dx", "ln", "x", "="] { model.sendKey(key) }
                XCTAssertNil(model.derivativeExplanation)
            }
        }
    }
    func testTwoDigitPowerExplanationThroughEditor() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { _, _ in "24*x" }) }
        await MainActor.run { for key in ["d/dx", "1", "2", "x", "x²", "+", "3", "4", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "24*x" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "24*x"); XCTAssertEqual(model.derivativeExplanation?.count, 4) }
    }
    func testNegativePowerExplanationThroughEditor() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { _, _ in "-2*x" }) }
        await MainActor.run { for key in ["d/dx", "-", "x", "x²", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "-2*x" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "-2*x"); XCTAssertEqual(model.derivativeExplanation?.count, 3) }
    }
    func testScaledPowerExplanationThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, _ in expression == "((2*(x^2))+3)" ? "4*x" : "unexpected" })
        }
        await MainActor.run { for key in ["d/dx", "2", "x", "x²", "+", "3", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "4*x" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "4*x"); XCTAssertEqual(model.derivativeExplanation?.count, 4) }
    }
    func testPowerPlusConstantExplanationThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, _ in expression == "((x^2)+3)" ? "2*x" : "unexpected" })
        }
        await MainActor.run { for key in ["d/dx", "x", "x²", "+", "3", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "2*x" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "2*x"); XCTAssertEqual(model.derivativeExplanation?.count, 3) }
    }
    func testTwoDigitLinearExplanationThroughEditor() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { _, _ in "12" }) }
        await MainActor.run { for key in ["d/dx", "1", "2", "x", "+", "3", "4", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "12" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "12"); XCTAssertEqual(model.derivativeExplanation?.count, 3) }
    }
    func testConstantFirstLinearExplanationThroughEditor() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { _, _ in "-2" }) }
        await MainActor.run { for key in ["d/dx", "3", "-", "2", "x", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "-2" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "-2"); XCTAssertEqual(model.derivativeExplanation?.count, 3) }
    }
    func testSignedConstantExplanationThroughEditor() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { _, _ in "0" }) }
        await MainActor.run { for key in ["d/dx", "-", "3", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "0" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "0"); XCTAssertEqual(model.derivativeExplanation?.count, 2) }
    }
    func testImplicitLinearExplanationThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { _, _ in "1" })
        }
        await MainActor.run { for key in ["d/dx", "x", "+", "3", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "1" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "1"); XCTAssertEqual(model.derivativeExplanation?.count, 3) }
    }
    func testScaledVariableExplanationThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, _ in expression == "(2*x)" ? "2" : "unexpected" })
        }
        await MainActor.run { for key in ["d/dx", "2", "x", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "2" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "2"); XCTAssertEqual(model.derivativeExplanation?.count, 2) }
    }
    func testLinearExplanationThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, _ in expression == "((2*x)+3)" ? "2" : "unexpected" })
        }
        await MainActor.run { for key in ["d/dx", "2", "x", "+", "3", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "2" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "2"); XCTAssertEqual(model.derivativeExplanation?.count, 3) }
    }
    func testTrigonometricExplanationUpdatesWithAngleMode() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, _ in
                expression == "sin(x)" ? "cos(x)" : "(1/180)*pi*cos((1/180)*x*pi)"
            })
        }
        await MainActor.run { for key in ["d/dx", "sin", "x", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(80))
        await MainActor.run {
            XCTAssertTrue(model.derivativeExplanation?.first?.contains("角度制") == true)
            model.toggleAngleUnit()
            XCTAssertNil(model.derivativeExplanation)
            model.sendKey("=")
        }
        try await Task.sleep(for: .milliseconds(80))
        await MainActor.run { XCTAssertTrue(model.derivativeExplanation?.first?.contains("弧度制") == true) }
    }
    func testVariableAndConstantExplanationThroughEditor() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, _ in expression == "x" ? "1" : "0" })
        }
        await MainActor.run { for key in ["d/dx", "x", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(80))
        await MainActor.run {
            XCTAssertEqual(model.derivativeExplanation?.count, 2)
            model.sendKey("AC")
            for key in ["d/dx", "5", "="] { model.sendKey(key) }
        }
        try await Task.sleep(for: .milliseconds(80))
        await MainActor.run { XCTAssertEqual(model.derivativeExplanation?.count, 2) }
    }
    func testPowerExplanationAndUnsupportedStateFollowResult() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, _ in
                expression == "(x^2)" ? "2*x" : "cos(x)"
            })
        }
        await MainActor.run { for key in ["d/dx", "x", "x²", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(80))
        await MainActor.run {
            XCTAssertTrue(model.hasDerivativeResult)
            XCTAssertEqual(model.derivativeExplanation?.count, 3)
            model.sendKey("AC")
            XCTAssertFalse(model.hasDerivativeResult)
            XCTAssertNil(model.derivativeExplanation)
            for key in ["d/dx", "sin", "x", "="] { model.sendKey(key) }
        }
        try await Task.sleep(for: .milliseconds(80))
        await MainActor.run { XCTAssertTrue(model.hasDerivativeResult); XCTAssertNil(model.derivativeExplanation) }
    }
    func testConstantBaseLogDerivativeUsesEditorInput() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, _ in
                expression == "(log(((x^2)+1))/log(2))" ? "2*x/(log(2)*(1 + x**2))" : "unexpected"
            })
        }
        await MainActor.run { for key in ["d/dx", "logₐ", "2", "→", "x", "x²", "+", "1", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "2*x/(log(2)*(1 + x**2))" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "2*x/(log(2)*(1 + x**2))") }
    }
    func testPositiveRootDerivativeUsesEditorInput() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, _ in
                expression == "(((x^2)+1)^(1/2))" ? "x/sqrt(1 + x**2)" : "unexpected"
            })
        }
        await MainActor.run { for key in ["d/dx", "√", "x", "x²", "+", "1", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "x/sqrt(1 + x**2)" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "x/sqrt(1 + x**2)"); XCTAssertEqual(model.derivativeExplanation?.count, 4) }
    }
    func testPositiveDenominatorDerivativeUsesEditorInput() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, _ in
                expression == "(x/((x^2)+1))" ? "-2*x**2/(1 + x**2)**2 + (1 + x**2)**(-1)" : "unexpected"
            })
        }
        await MainActor.run { for key in ["d/dx", "x", "▭/▭", "x", "x²", "+", "1", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "-2*x**2/(1 + x**2)**2 + (1 + x**2)**(-1)" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "-2*x**2/(1 + x**2)**2 + (1 + x**2)**(-1)") }
    }
    func testPositiveLogDerivativeUsesEditorInput() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, _ in
                expression == "log(((x^2)+1))" ? "2*x/(1 + x**2)" : "unexpected"
            })
        }
        await MainActor.run { for key in ["d/dx", "ln", "x", "x²", "+", "1", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "2*x/(1 + x**2)" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "2*x/(1 + x**2)"); XCTAssertEqual(model.derivativeExplanation?.count, 4) }
    }
    func testPiCoefficientDerivativeUsesEditorInput() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, _ in
                expression == "(pi*x)" ? "pi" : "unexpected"
            })
        }
        await MainActor.run { for key in ["d/dx", "π", "x", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "pi" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "pi") }
    }
    func testInverseTangentDerivativeUsesOutputAngleUnit() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, _ in
                if expression == "((atan(x)*180)/pi)" { return "180/(pi*(1 + x**2))" }
                if expression == "atan(x)" { return "(1 + x**2)**(-1)" }
                return "unexpected"
            })
        }
        await MainActor.run { for key in ["d/dx", "tan⁻¹", "x", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "180/(pi*(1 + x**2))" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "180/(pi*(1 + x**2))")
            model.toggleAngleUnit()
            model.sendKey("=")
        }
        await waitForCalculationState { model.calculationResult == "(1 + x**2)**(-1)" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "(1 + x**2)**(-1)") }
    }

    func testExponentialDerivativeUsesEditorInput() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, _ in
                expression == "(E^x)" ? "exp(x)" : "unexpected"
            })
        }
        await MainActor.run { for key in ["d/dx", "eˣ", "x", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "exp(x)" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "exp(x)"); XCTAssertEqual(model.derivativeExplanation?.count, 2) }
    }
    func testAngleSwitchRejectsLateDegreeDerivative() async throws {
        let started = expectation(description: "degree derivative started")
        let returned = expectation(description: "degree derivative returned")
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, _ in
                if expression == "sin(((x*pi)/180))" {
                    started.fulfill()
                    try? await Task.sleep(for: .milliseconds(200))
                    returned.fulfill()
                    return "old-degree"
                }
                return expression == "sin(x)" ? "cos(x)" : "unexpected"
            })
        }
        await MainActor.run { for key in ["d/dx", "sin", "x", "="] { model.sendKey(key) } }
        await fulfillment(of: [started], timeout: 2)
        await MainActor.run { model.toggleAngleUnit(); model.sendKey("=") }
        await fulfillment(of: [returned], timeout: 2)
        await waitForCalculationState { model.calculationResult == "cos(x)" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "cos(x)") }
    }
    func testTrigonometricDerivativeRecalculatesWhenAngleModeChanges() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, _ in
                if expression == "sin(((x*pi)/180))" { return "(1/180)*pi*cos((1/180)*x*pi)" }
                if expression == "sin(x)" { return "cos(x)" }
                return "unexpected"
            })
        }
        await MainActor.run { for key in ["d/dx", "sin", "x", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "(1/180)*pi*cos((1/180)*x*pi)" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "(1/180)*pi*cos((1/180)*x*pi)")
            model.toggleAngleUnit()
            model.sendKey("=")
        }
        await waitForCalculationState { model.calculationResult == "cos(x)" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "cos(x)") }
    }
    func testEditorDerivativeSchedulesAndCommitsResult() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let history = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, variable in
                XCTAssertEqual(variable, "x")
                return expression == "(x^2)" ? "2*x" : "1"
            }, historyStore: history)
        }
        await MainActor.run { for key in ["d/dx", "x", "x²", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "2*x" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "2*x") }
        let entry = try XCTUnwrap(history.load().first)
        XCTAssertEqual(entry.result, "2*x")
        guard case .derivative = entry.snapshot.expression.first else { return XCTFail("expected original derivative") }
    }

    func testEmptyAndUnsupportedDerivativeDoNotEnterRelation() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { _, _ in XCTFail("unsupported expression"); return "" })
            model.sendKey("d/dx")
            XCTAssertEqual(model.diagnostics.first?.kind, .missingOperand)
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "请补齐算式")
            model.sendKey("tan")
            model.sendKey("x")
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "暂不支持此算式")
            XCTAssertEqual(model.snapshot.expression.count, 1)
        }
    }

    func testNestedDerivativeOutsideSupportedScopeShowsUnsupported() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { _, _ in XCTFail("nested derivative is unsupported"); return "" })
            for key in ["1", "+", "d/dx", "x", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "暂不支持此算式")
            XCTAssertEqual(model.snapshot.expression.count, 3)
        }
    }

    func testCancelledDerivativeCannotReplaceNewFormula() async throws {
        let started = expectation(description: "derivative started")
        let returned = expectation(description: "old derivative returned")
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, _ in
                guard expression == "(x^2)" else { return "1" }
                started.fulfill()
                try? await Task.sleep(for: .milliseconds(200))
                returned.fulfill()
                return "old"
            })
        }
        await MainActor.run { for key in ["d/dx", "x", "x²", "="] { model.sendKey(key) } }
        await fulfillment(of: [started], timeout: 2)
        await MainActor.run { for key in ["AC", "3"] { model.sendKey(key) } }
        await fulfillment(of: [returned], timeout: 2)
        await waitForCalculationState { model.calculationPreview == "3" }
        await MainActor.run { XCTAssertEqual(model.calculationPreview, "3"); XCTAssertNil(model.calculationResult) }
    }
}
