import XCTest
import MathEditorCore
import PaperCalcUI

final class PrototypeWiringTests: XCTestCase {
    func testDedicatedNegativeSignKeyboardMapping() async {
        await MainActor.run {
            XCTAssertEqual(KeyMap.editorKey(for: "(−)"), "neg")
            XCTAssertTrue(KeyMap.isSupportedByEditorCore("neg"))
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["3", "×10ⁿ", "(−)", "2", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "3/100")
        }
    }

    func testLargeCombinatorialFractionAndOuterOperation() async {
        await MainActor.run {
            var calls = 0
            let fractional = CalculatorScreenModel(enableAnimation: false, combinatorial: { n, r, combination in
                calls += 1
                XCTAssertEqual(n, 100)
                XCTAssertEqual(r, 50)
                XCTAssertTrue(combination)
                return "100891344545564193334812497256"
            })
            for key in ["1", "0", "0", "nCr", "1", "0", "0", "▭/▭", "2"] { fractional.sendKey(key) }
            XCTAssertEqual(fractional.calculationPreview, "100891344545564193334812497256")
            XCTAssertGreaterThan(calls, 0)
            calls = 0
            let outer = CalculatorScreenModel(enableAnimation: false, combinatorial: { _, _, _ in
                calls += 1
                return "100891344545564193334812497256"
            })
            for key in ["1", "0", "0", "nCr", "5", "0"] { outer.sendKey(key) }
            calls = 0
            for key in ["+", "1"] { outer.sendKey(key) }
            XCTAssertEqual(calls, 0)
            XCTAssertNil(outer.calculationPreview)
        }
    }

    func testLargeCombinatorialStructuredOperands() async {
        await MainActor.run {
            var calls: [(Int, Int, Bool)] = []
            let model = CalculatorScreenModel(enableAnimation: false, combinatorial: { n, r, combination in
                calls.append((n, r, combination))
                return n == 100 && r == 50 && combination ? "100891344545564193334812497256" : "other"
            })
            for key in ["(", "5", "0", "+", "5", "0", ")", "nCr", "(", "2", "5", "+", "2", "5", ")"] { model.sendKey(key) }
            XCTAssertEqual(model.calculationPreview, "100891344545564193334812497256")
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "100891344545564193334812497256")
            XCTAssertTrue(calls.contains { $0.0 == 100 && $0.1 == 50 && $0.2 })

            let invalid = CalculatorScreenModel(enableAnimation: false, combinatorial: { _, _, _ in
                XCTFail("invalid operands must not reach backend")
                return ""
            })
            for key in ["1", "0", "0", "nCr", "(", "1", "0", "1", ")", "="] { invalid.sendKey(key) }
            XCTAssertEqual(invalid.calculationResult, "超出实数定义域")
        }
    }

    func testModuloKeyboardResult() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["7", "mod", "3", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "1")
        }
    }

    func testLargeCombinatorialPreviewAndResult() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, combinatorial: { n, r, combination in
                XCTAssertEqual(n, 100)
                XCTAssertEqual(r, 50)
                XCTAssertTrue(combination)
                return "100891344545564193334812497256"
            })
            for key in ["1", "0", "0", "nCr", "5", "0"] { model.sendKey(key) }
            XCTAssertEqual(model.calculationPreview, "100891344545564193334812497256")
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "100891344545564193334812497256")
        }
    }

    func testCombinatorialKeyboardOperations() async {
        await MainActor.run {
            for (keys, result) in [(["5", "nCr", "2", "="], "10"), (["5", "nPr", "2", "="], "20")] {
                let model = CalculatorScreenModel(enableAnimation: false)
                for key in keys { model.sendKey(key) }
                XCTAssertEqual(model.calculationResult, result)
            }
        }
    }

    func testScientificNotationKeyboardAndResult() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", ".", "2", "×10ⁿ", "3", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "1200")
            let negative = CalculatorScreenModel(enableAnimation: false)
            for key in ["3", "×10ⁿ", "−", "2", "="] { negative.sendKey(key) }
            XCTAssertEqual(negative.calculationResult, "3/100")
        }
    }


    func testExponentialKeysAndExactIntegerPower() async {
        await MainActor.run {
            let natural = CalculatorScreenModel(enableAnimation: false, exponential: { base10, numerator, denominator in
                XCTAssertFalse(base10)
                XCTAssertEqual([numerator, denominator], ["1", "1"])
                return "2.718281828459045235360287471352662497757"
            })
            for key in ["eˣ", "1", "="] { natural.sendKey(key) }
            XCTAssertEqual(natural.calculationResult, "≈2.718281828")
            let integer = CalculatorScreenModel(enableAnimation: false, exponential: { _, _, _ in
                XCTFail("integer power should remain exact")
                return ""
            })
            for key in ["10ˣ", "2", "="] { integer.sendKey(key) }
            XCTAssertEqual(integer.calculationResult, "100")
            let fractional = CalculatorScreenModel(enableAnimation: false, exponential: { base10, numerator, denominator in
                XCTAssertTrue(base10)
                XCTAssertEqual([numerator, denominator], ["1", "2"])
                return "3.162277660168379331998893544432718533720"
            })
            for key in ["10ˣ", ".", "5", "="] { fractional.sendKey(key) }
            XCTAssertEqual(fractional.calculationResult, "≈3.16227766")
        }
    }

    func testNegativeAndIncompleteExponential() async {
        await MainActor.run {
            let negative = CalculatorScreenModel(enableAnimation: false, exponential: { base10, numerator, denominator in
                XCTAssertFalse(base10)
                XCTAssertEqual([numerator, denominator], ["-1", "1"])
                return "0.3678794411714423215955237701614608674458"
            })
            for key in ["eˣ", "−", "1", "="] { negative.sendKey(key) }
            XCTAssertEqual(negative.calculationResult, "≈0.3678794412")
            let incomplete = CalculatorScreenModel(enableAnimation: false, exponential: { _, _, _ in
                XCTFail("incomplete exponent must not reach backend")
                return ""
            })
            for key in ["eˣ", "="] { incomplete.sendKey(key) }
            XCTAssertNotNil(incomplete.calculationResult)
        }
    }

    func testInverseHyperbolicFractionAndEndpoint() async {
        await MainActor.run {
            let fractional = CalculatorScreenModel(enableAnimation: false, hyperbolic: { name, numerator, denominator in
                XCTAssertEqual([name, numerator, denominator], ["atanh", "1", "2"])
                return "0.5493061443340548456976226184612628523237"
            })
            for key in ["tanh⁻¹", ".", "5", "="] { fractional.sendKey(key) }
            XCTAssertEqual(fractional.calculationResult, "≈0.5493061443")

            let endpoint = CalculatorScreenModel(enableAnimation: false, hyperbolic: { name, numerator, denominator in
                XCTAssertEqual([name, numerator, denominator], ["acosh", "1", "1"])
                return "0"
            })
            for key in ["cosh⁻¹", "1", "="] { endpoint.sendKey(key) }
            XCTAssertEqual(endpoint.calculationResult, "≈0")

            let invalid = CalculatorScreenModel(enableAnimation: false, hyperbolic: { _, _, _ in
                XCTFail("domain endpoint must not reach backend")
                return ""
            })
            for key in ["tanh⁻¹", "−", "1", "="] { invalid.sendKey(key) }
            XCTAssertEqual(invalid.calculationResult, "超出实数定义域")
        }
    }

    func testInverseHyperbolicVariantsAndDomains() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, hyperbolic: { name, numerator, denominator in
                XCTAssertEqual([name, numerator, denominator], ["asinh", "1", "1"])
                return "0.8813735870195430252326093249797923090282"
            })
            for key in ["sinh⁻¹", "1", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "≈0.881373587")
            model.toggleAngleUnit()
            XCTAssertEqual(model.calculationResult, "≈0.881373587")

            for keys in [["cosh⁻¹", "0", "="], ["tanh⁻¹", "1", "="]] {
                let invalid = CalculatorScreenModel(enableAnimation: false, hyperbolic: { _, _, _ in
                    XCTFail("invalid argument must not reach backend")
                    return ""
                })
                for key in keys { invalid.sendKey(key) }
                XCTAssertEqual(invalid.calculationResult, "超出实数定义域")
            }
        }
    }

    func testHyperbolicVariantsAndLargeScientificResult() async {
        await MainActor.run {
            for (name, expected) in [("cosh", "1"), ("tanh", "0")] {
                let model = CalculatorScreenModel(enableAnimation: false, hyperbolic: { function, numerator, denominator in
                    XCTAssertEqual([function, numerator, denominator], [name, "0", "1"])
                    return expected
                })
                for key in [name, "0", "="] { model.sendKey(key) }
                XCTAssertEqual(model.calculationResult, "≈" + expected)
            }

            let large = CalculatorScreenModel(enableAnimation: false, hyperbolic: { name, numerator, denominator in
                XCTAssertEqual(name, "cosh")
                XCTAssertEqual(denominator, "1")
                if numerator != "1000" { return "1" }
                return "9.850355570085234969444396761216615626585e433"
            })
            for key in ["cosh", "1", "0", "0", "0", "="] { large.sendKey(key) }
            XCTAssertEqual(large.calculationResult, "≈9.85035557e+433")
        }
    }

    func testHyperbolicVariantsIgnoreAngleMode() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, hyperbolic: { name, numerator, denominator in
                XCTAssertEqual([name, numerator, denominator], ["sinh", "1", "1"])
                return "1.175201193643801456882381850595600815156"
            })
            for key in ["sinh", "1", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "≈1.175201194")
            model.toggleAngleUnit()
            XCTAssertEqual(model.calculationResult, "≈1.175201194")
            model.setDisplayPrecision(30)
            XCTAssertEqual(model.calculationResult, "≈1.1752011936438014568823818506")
        }
    }

    func testApproximateResultFormatsExtremeExponentsAndRounding() async {
        await MainActor.run {
            let values = [
                ("1.234567890123456789e+200", "≈1.23456789e+200"),
                ("-9.9999999996e+200", "≈-1e+201"),
                ("1.234567890500000000001e-200", "≈1.234567891e-200")
            ]
            for (source, expected) in values {
                let model = CalculatorScreenModel(enableAnimation: false, trigonometric: { _, _, _, _ in source })
                for key in ["sin", "1", "="] { model.sendKey(key) }
                XCTAssertEqual(model.calculationResult, expected)
            }
        }
    }

    func testInverseTrigonometricVariantsAndBoundaryInputs() async {
        await MainActor.run {
            let cases = [
                ("sin⁻¹", "asin", "0"),
                ("cos⁻¹", "acos", "90"),
                ("tan⁻¹", "atan", "0")
            ]
            for (key, name, expected) in cases {
                let model = CalculatorScreenModel(enableAnimation: false, trigonometric: { function, numerator, denominator, degrees in
                    XCTAssertEqual([function, numerator, denominator], [name, "0", "1"])
                    XCTAssertTrue(degrees)
                    return expected
                })
                for input in [key, "0", "="] { model.sendKey(input) }
                XCTAssertEqual(model.calculationResult, "≈" + expected)
            }

            let invalid = CalculatorScreenModel(enableAnimation: false, trigonometric: { _, _, _, _ in
                XCTFail("out-of-domain argument must not reach backend")
                return ""
            })
            for key in ["sin⁻¹", "−", "2", "="] { invalid.sendKey(key) }
            XCTAssertEqual(invalid.calculationResult, "超出实数定义域")
        }
    }

    func testInverseTrigonometricVariantAndModeSwitch() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, trigonometric: { name, numerator, denominator, degrees in
                XCTAssertEqual([name, numerator, denominator], ["asin", "1", "1"])
                return degrees ? "90.00000000000000000000000000000000000000"
                               : "1.570796326794896619231321691639751442099"
            })
            for key in ["sin⁻¹", "1", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "≈90")
            model.toggleAngleUnit()
            XCTAssertNil(model.calculationResult)
            XCTAssertEqual(model.calculationPreview, "≈1.570796327")

            let invalid = CalculatorScreenModel(enableAnimation: false, trigonometric: { _, _, _, _ in
                XCTFail("invalid inverse trigonometric argument")
                return ""
            })
            for key in ["cos⁻¹", "2", "="] { invalid.sendKey(key) }
            XCTAssertEqual(invalid.calculationResult, "超出实数定义域")
        }
    }

    func testTangentRejectsPositiveNegativeAndFractionalPoleInputs() async {
        await MainActor.run {
            let cases = [
                ["tan", "2", "7", "0", "="],
                ["tan", "−", "9", "0", "="],
                ["tan", "1", "8", "0", "▭/▭", "2", "="]
            ]
            for keys in cases {
                let model = CalculatorScreenModel(enableAnimation: false, trigonometric: { _, numerator, denominator, degrees in
                    if degrees, denominator == "1", let angle = Int64(numerator) {
                        XCTAssertNotEqual(angle % 180, 90)
                        XCTAssertNotEqual(angle % 180, -90)
                    }
                    return "0"
                })
                for key in keys { model.sendKey(key) }
                XCTAssertEqual(model.calculationResult, "超出实数定义域")
            }
        }
    }

    func testTangentPoleAndModeSwitch() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, trigonometric: { name, numerator, denominator, degrees in
                XCTAssertEqual(name, "tan")
                XCTAssertEqual(denominator, "1")
                if numerator == "9" { return "0.1583844403245363" }
                XCTAssertEqual(numerator, "90")
                XCTAssertFalse(degrees)
                return "-1.995200412208242"
            })
            for key in ["tan", "9", "0", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "超出实数定义域")
            model.toggleAngleUnit()
            XCTAssertNil(model.calculationResult)
            XCTAssertEqual(model.calculationPreview, "≈-1.995200412")
        }
    }

    func testCosineModeChangesAndUnrelatedResultsStaySubmitted() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, trigonometric: { name, number, denominator, degrees in
                XCTAssertEqual(name, "cos")
                XCTAssertEqual(denominator, "1")
                if number == "9" { return "0.9876883405951377" }
                XCTAssertEqual(number, "90")
                return degrees ? "0" : "-0.4480736161291701"
            })
            for key in ["cos", "9", "0", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "≈0")
            model.angleUnit = .rad
            XCTAssertNil(model.calculationResult)
            XCTAssertEqual(model.calculationPreview, "≈-0.4480736161")
            for key in ["AC", "2", "="] { model.sendKey(key) }
            model.toggleAngleUnit()
            XCTAssertEqual(model.calculationResult, "2")
        }
    }

    func testTrigonometricModeRefreshesPreviewAndClearsOldSubmission() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, trigonometric: { name, numerator, denominator, degrees in
                XCTAssertEqual([name, numerator, denominator], ["sin", "1", "1"])
                return degrees ? "0.01745240643728351281941897851631619247225"
                               : "0.8414709848078965066525023216302989996226"
            })
            for key in ["sin", "1"] { model.sendKey(key) }
            XCTAssertEqual(model.calculationPreview, "≈0.01745240644")
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "≈0.01745240644")
            model.toggleAngleUnit()
            XCTAssertNil(model.calculationResult)
            XCTAssertEqual(model.calculationPreview, "≈0.8414709848")
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "≈0.8414709848")
        }
    }

    func testArbitraryBaseLogarithmPreviewAndDomain() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, arbitraryLogarithm: {
                numerator, denominator, baseNumerator, baseDenominator in
                XCTAssertEqual([numerator, denominator, baseNumerator, baseDenominator], ["8", "1", "2", "1"])
                return "3.000000000000000000000000000000000000000"
            })
            for key in ["logₐ", "2", "→", "8"] { model.sendKey(key) }
            XCTAssertEqual(model.calculationPreview, "≈3")
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "≈3")

            let invalid = CalculatorScreenModel(enableAnimation: false, arbitraryLogarithm: { _, _, _, _ in
                XCTFail("invalid base must not reach backend")
                return ""
            })
            for key in ["logₐ", "1", "→", "8", "="] { invalid.sendKey(key) }
            XCTAssertEqual(invalid.calculationResult, "超出实数定义域")
        }
    }

    func testArbitraryBaseLogarithmFractionAndIncompleteCells() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, arbitraryLogarithm: {
                numerator, denominator, baseNumerator, baseDenominator in
                XCTAssertEqual([numerator, denominator, baseNumerator, baseDenominator], ["8", "1", "1", "2"])
                return "-3.000000000000000000000000000000000000000"
            })
            for key in ["logₐ", "1", "▭/▭", "2", "→", "→", "8"] { model.sendKey(key) }
            XCTAssertEqual(model.calculationPreview, "≈-3")

            let incomplete = CalculatorScreenModel(enableAnimation: false, arbitraryLogarithm: { _, _, _, _ in
                XCTFail("incomplete input must not reach backend")
                return ""
            })
            for key in ["logₐ", "2", "→", "="] { incomplete.sendKey(key) }
            XCTAssertEqual(incomplete.calculationResult, "请补齐算式")
        }
    }

    func testArbitraryLogarithmRejectsInvalidInputs() async {
        await MainActor.run {
            let invalidInputs = [
                ["logₐ", "0", "→", "8", "="],
                ["logₐ", "−", "2", "→", "8", "="],
                ["logₐ", "2", "→", "0", "="]
            ]
            for keys in invalidInputs {
                let model = CalculatorScreenModel(enableAnimation: false, arbitraryLogarithm: { _, _, _, _ in
                    XCTFail("invalid input must not reach backend")
                    return ""
                })
                for key in keys { model.sendKey(key) }
                XCTAssertEqual(model.calculationResult, "超出实数定义域")
            }
        }
    }

    func testLogarithmUsesCurrentSnapshotAndPrecision() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, logarithm: { numerator, denominator, base10 in
                XCTAssertEqual(numerator, "2")
                XCTAssertEqual(denominator, "1")
                XCTAssertFalse(base10)
                return "0.6931471805599453094172321214581765680755"
            })
            for key in ["ln", "2"] { model.sendKey(key) }
            XCTAssertEqual(model.calculationPreview, "≈0.6931471806")
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "≈0.6931471806")
            model.setDisplayPrecision(30)
            XCTAssertEqual(model.calculationResult, "≈0.693147180559945309417232121458")
            model.sendKey("AC")
            XCTAssertNil(model.calculationResult)
        }
    }

    func testLogarithmFractionAndNegativeResult() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, logarithm: { numerator, denominator, base10 in
                XCTAssertEqual(numerator, "1")
                XCTAssertFalse(base10)
                if denominator == "1" { return "0" }
                XCTAssertEqual(denominator, "2")
                return "-0.6931471805599453094172321214581765680755"
            })
            for key in ["ln", "1", "▭/▭", "2"] { model.sendKey(key) }
            XCTAssertEqual(model.calculationPreview, "≈-0.6931471806")
            model.sendKey("=")
            model.setDisplayPrecision(30)
            XCTAssertEqual(model.calculationResult, "≈-0.693147180559945309417232121458")
        }
    }

    func testCommonLogarithmAndScientificNotationRounding() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, logarithm: { numerator, denominator, base10 in
                XCTAssertEqual(denominator, "1")
                XCTAssertTrue(base10)
                if numerator == "1" { return "0" }
                XCTAssertEqual(numerator, "10")
                return "1.234567890123456789e-18"
            })
            for key in ["log", "1", "0"] { model.sendKey(key) }
            let preview = model.calculationPreview ?? ""
            XCTAssertTrue(preview.hasPrefix("≈"))
            XCTAssertEqual(
                Decimal(string: String(preview.dropFirst()), locale: Locale(identifier: "en_US_POSIX")),
                Decimal(string: "1.234567890e-18", locale: Locale(identifier: "en_US_POSIX"))
            )
        }
    }

    func testLogarithmPropagatesIncompleteAndDivisionErrors() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, logarithm: { numerator, denominator, _ in
                XCTAssertNotEqual(numerator, "0")
                XCTAssertNotEqual(denominator, "0")
                return "0"
            })
            model.sendKey("ln")
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "请补齐算式")
            for key in ["1", "▭/▭", "0", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "分母不能为零")
        }
    }

    func testLogarithmRejectsNonPositiveArgument() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, logarithm: { _, _, _ in
                XCTFail("domain errors must not reach the backend")
                return ""
            })
            for key in ["ln", "0", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "超出实数定义域")
        }
    }

    func testLargeFactorialUsesBackendAndClearsWhenEdited() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, factorial: { number in
                XCTAssertEqual(number, 21)
                return "51090942171709440000"
            })
            for key in ["2", "1", "n!"] { model.sendKey(key) }
            XCTAssertEqual(model.calculationPreview, "51090942171709440000")
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "51090942171709440000")
            model.sendKey("AC")
            XCTAssertNil(model.calculationResult)
            XCTAssertNil(model.calculationPreview)
        }
    }

    func testAbsoluteValueKeyboardPreviewsAndSubmits() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["|x|", "−", "3", "|x|"] { model.sendKey(key) }
            XCTAssertEqual(model.calculationPreview, "3")
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "3")
        }
    }

    func testFactorialKeyPreviewsAndSubmits() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["5", "n!"] { model.sendKey(key) }
            XCTAssertEqual(model.calculationPreview, "120")
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "120")
        }
    }

    func testReciprocalKeyPreviewsAndHandlesZero() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["4", "x⁻¹"] { model.sendKey(key) }
            XCTAssertEqual(model.calculationPreview, "1/4")
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "1/4")
            for key in ["AC", "0", "x⁻¹", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "分母不能为零")
        }
    }

    func testFractionAbsorptionAnimationCoversTheWholePercentage() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["5", "0", "%"] { model.sendKey(key) }
            let before = model.snapshot
            model.sendKey("▭/▭")
            let transition = AbsorbTransition.detect(before: before, after: model.snapshot)
            XCTAssertEqual(transition?.absorbedRange, 0..<2)
            XCTAssertEqual(transition?.absorbedDisplayText, "50%")
        }
    }

    func testPercentageAbsorptionUsesTheCompleteOperand() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["5", "0", "%", "▭/▭", "2"] { model.sendKey(key) }
            XCTAssertEqual(model.calculationPreview, "1/4")
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "1/4")
        }
    }

    func testPercentageKeyPreviewsAndSubmits() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["2", "0", "0", "×", "1", "5", "%"] { model.sendKey(key) }
            XCTAssertEqual(model.calculationPreview, "30")
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "30")
        }
    }

    func testSquareRootOfFractionUsesExactOperands() async {
        await MainActor.run {
            let model = CalculatorScreenModel(
                enableAnimation: false,
                squareRootFraction: { numerator, denominator in
                    XCTAssertEqual(numerator, "2")
                    XCTAssertEqual(denominator, "3")
                    return "0.8164965809277260327324280249019637973220"
                }
            )
            for key in ["√", "2", "▭/▭", "3"] { model.sendKey(key) }
            XCTAssertEqual(model.calculationPreview, "√(2/3)")
            model.sendKey("=")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "0.8164965809")
        }
    }

    func testSquareRootOfIntegerExpressionAndBackendFailure() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, squareRoot: { value in
                XCTAssertEqual(value, "2")
                return "1.414213562373095048801688724209698078570"
            })
            for key in ["√", "1", "+", "1"] { model.sendKey(key) }
            XCTAssertEqual(model.calculationPreview, "√2")
            model.sendKey("=")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "1.414213562")

            let failing = CalculatorScreenModel(enableAnimation: false, squareRoot: { _ in
                throw NSError(domain: "test", code: 1)
            })
            for key in ["√", "2"] { failing.sendKey(key) }
            let expression = failing.snapshot.expression
            failing.sendKey("=")
            XCTAssertEqual(failing.calculationResult, "无法计算")
            XCTAssertEqual(failing.snapshot.expression, expression)
        }
    }

    func testSquareRootPreviewAndResultSwitching() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, squareRoot: { _ in
                "1.414213562373095048801688724209698078570"
            })
            model.sendKey("√")
            model.sendKey("2")
            XCTAssertEqual(model.calculationPreview, "√2")
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "√2")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "1.414213562")
            model.setDisplayPrecision(30)
            XCTAssertEqual(model.calculationResult, "1.41421356237309504880168872421")
            model.sendKey("AC")
            XCTAssertNil(model.calculationResult)
        }
    }

    func testUnsupportedNumericCalculationShowsFeedbackWithoutChangingFormula() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["√", "2"] { model.sendKey(key) }
            let expression = model.snapshot.expression
            model.sendKey("=")
            XCTAssertEqual(model.snapshot.expression, expression)
            XCTAssertEqual(model.calculationResult, "暂不支持此算式")
        }
    }

    func testScientificInputsUseTheSamePreviewAndSubmission() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["0", ".", "1", "+", ".", "2"] { model.sendKey(key) }
            XCTAssertEqual(model.calculationPreview, "3/10")
            model.sendKey("=")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "0.3")

            model.sendKey("AC")
            for key in ["2", "xⁿ", "−", "3", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "1/8")

            model.sendKey("AC")
            for key in ["√", "−", "4", "="] { model.sendKey(key) }
            XCTAssertNil(model.calculationPreview)
            XCTAssertEqual(model.calculationResult, "超出实数定义域")
        }
    }

    func testDisplayPrecisionUpdatesSubmittedDecimal() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "▭/▭", "3", "="] { model.sendKey(key) }
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "0.3333333333")
            model.setDisplayPrecision(30)
            XCTAssertEqual(model.calculationResult, "0.333333333333333333333333333333")
            XCTAssertEqual(model.calculationPreview, "1/3")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "1/3")
        }
    }

    func testPreviewAndDecimalToggleFollowTheCurrentExpression() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "▭/▭"] { model.sendKey(key) }
            XCTAssertNil(model.calculationPreview)
            model.sendKey("2")
            XCTAssertEqual(model.calculationPreview, "1/2")

            model.sendKey("=")
            XCTAssertTrue(model.canToggleCalculationFormat)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "0.5")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "1/2")

            model.sendKey("⌫")
            XCTAssertNil(model.calculationPreview)
            XCTAssertNil(model.calculationResult)
            XCTAssertFalse(model.canToggleCalculationFormat)
        }
    }

    func testEqualsSubmitsExactFractionAndClearsResultAfterEditing() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "▭/▭", "2", "→", "+", "1", "▭/▭", "3", "="] {
                model.sendKey(key)
            }
            XCTAssertEqual(model.calculationResult, "5/6")
            model.sendKey("←")
            XCTAssertEqual(model.calculationResult, "5/6")
            model.sendKey("AC")
            XCTAssertNil(model.calculationResult)
        }
    }

    func testEqualsStillEntersTheSummationIndexRelation() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["Σ", "k", "=", "1"] {
                model.sendKey(key)
            }
            XCTAssertEqual(model.snapshot.expression, [
                .sum(lower: [.variable("k"), .operatorSymbol("="), .number("1")], upper: [], body: [])
            ])
            XCTAssertNil(model.calculationResult)
        }
    }

    func testP302BackspaceKeyReachesEditorAndUnwrapsEmptyDenominator() async {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            model.sendKey("3")
            model.sendKey("▭/▭")
            model.sendKey("⌫")
            return model.snapshot
        }

        XCTAssertEqual(snapshot.expression, [.number("3")])
        XCTAssertEqual(snapshot.cursor, Cursor(path: [], position: 1))
    }

    // Case 1: Press 3 then ▭/▭ -> numerator is 3, cursor in denominator at 0
    func testCase1_ThreeThenFractionAbsorbsIntoNumerator() async {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            model.sendKey("3")
            model.sendKey("▭/▭")
            return model.snapshot
        }

        XCTAssertEqual(
            snapshot.expression,
            [.fraction([.number("3")], [])]
        )
        XCTAssertEqual(
            snapshot.cursor,
            Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 0)
        )
    }

    // Case 2: Follow with x, +, 1 -> denominator becomes x+1, cursor at denominator end (3)
    func testCase2_ContinueWithXPlusOneFillsDenominator() async {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["3", "▭/▭", "x", "+", "1"] {
                model.sendKey(key)
            }
            return model.snapshot
        }

        XCTAssertEqual(
            snapshot.expression,
            [
                .fraction(
                    [.number("3")],
                    [.variable("x"), .operatorSymbol("+"), .number("1")]
                )
            ]
        )
        XCTAssertEqual(
            snapshot.cursor,
            Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 3)
        )
    }

    // Case 3: Press 3, ▭/▭, then immediately x during 150ms animation -> x queues and enters denominator after 150ms
    func testCase3_KeyPressedDuring150msAbsorbAnimationQueuesWithoutLoss() async throws {
        let result = try await runCase3OnMainActor()

        XCTAssertTrue(result.wasAnimatingInitially)
        XCTAssertEqual(result.totalDurationMs, 150)
        XCTAssertEqual(result.initialQueue, ["x"])
        XCTAssertFalse(result.isAnimatingAfter)
        XCTAssertTrue(result.finalQueue.isEmpty)
        XCTAssertEqual(
            result.finalSnapshot.expression,
            [.fraction([.number("3")], [.variable("x")])]
        )
        XCTAssertEqual(
            result.finalSnapshot.cursor,
            Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 1)
        )
    }

    // F5 Case 1 & 2: Parenthesis input and absorbing whole parenthesized expression into fraction numerator
    func testParenthesisInputAndWholeGroupAbsorption() async {
        let (closedSnap, transition, afterFracSnap) = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["(", "2", "+", "3", ")"] {
                model.sendKey(key)
            }
            let closed = model.snapshot
            model.sendKey("▭/▭")
            let afterFrac = model.snapshot
            let detected = AbsorbTransition.detect(before: closed, after: afterFrac)
            return (closed, detected, afterFrac)
        }

        let expectedParen = FormulaNode.paren(
            [.number("2"), .operatorSymbol("+"), .number("3")],
            close: .real
        )
        XCTAssertEqual(closedSnap.expression, [expectedParen])
        XCTAssertEqual(closedSnap.cursor, Cursor(path: [], position: 1))

        XCTAssertNotNil(transition)
        XCTAssertEqual(transition?.absorbedDisplayText, "(2+3)")
        XCTAssertEqual(afterFracSnap.expression, [.fraction([expectedParen], [])])
        XCTAssertEqual(
            afterFracSnap.cursor,
            Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 0)
        )
    }

    // F5 Case 3: Fraction absorption inside an open parenthesis content cell
    func testFractionAbsorptionInsideParenthesisContentCell() async {
        let (transition, afterSnap) = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["(", "2", "+", "3"] {
                model.sendKey(key)
            }
            let before = model.snapshot
            model.sendKey("▭/▭")
            let after = model.snapshot
            return (AbsorbTransition.detect(before: before, after: after), after)
        }

        XCTAssertNotNil(transition)
        XCTAssertEqual(transition?.parentCellPath, [CursorPath(atom: 0, slot: .content)])
        XCTAssertEqual(transition?.absorbedDisplayText, "3")
        XCTAssertEqual(
            afterSnap.cursor,
            Cursor(
                path: [
                    CursorPath(atom: 0, slot: .content),
                    CursorPath(atom: 2, slot: .denominator)
                ],
                position: 0
            )
        )
    }

    // F5 Case 4: Left and right cursor navigation keys wired through KeyMap
    func testLeftAndRightCursorKeysNavigateAcrossFraction() async {
        let (afterRight, afterLeft) = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["3", "▭/▭", "x", "→"] {
                model.sendKey(key)
            }
            let rightSnap = model.snapshot
            model.sendKey("←")
            let leftSnap = model.snapshot
            return (rightSnap, leftSnap)
        }

        XCTAssertEqual(afterRight.cursor, Cursor(path: [], position: 1))
        XCTAssertEqual(afterLeft.cursor, Cursor(path: [], position: 0))
    }

    // M1 P3-04 Case 5 (CalculatorScreenModel layer): DEG/RAD toolbar state above formula editor toggles between DEG and RAD outside keyboard cells
    func testP304Case5_AngleUnitModelTogglesBetweenDegAndRadOutsideKeyboard() async {
        let (initialText, afterFirstToggle, afterSecondToggle, stateChangeCount) = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            var changes = 0
            model.onStateChange = { changes += 1 }

            let initial = model.visibleAngleUnitText
            model.toggleAngleUnit()
            let first = model.visibleAngleUnitText
            model.toggleAngleUnit()
            let second = model.visibleAngleUnitText
            return (initial, first, second, changes)
        }

        XCTAssertEqual(AngleUnit.allCases.map(\.visibleText), ["DEG", "RAD"])
        XCTAssertEqual(initialText, "DEG")
        XCTAssertEqual(afterFirstToggle, "RAD")
        XCTAssertEqual(afterSecondToggle, "DEG")
        XCTAssertEqual(stateChangeCount, 2)

        for page in KeyboardPage.allCases {
            for key in page.allRows.joined() {
                XCTAssertNotEqual(key.label.uppercased(), "DEG")
                XCTAssertNotEqual(key.label.uppercased(), "RAD")
            }
        }
    }

    // M1 P3 Integration Cases 1-3: Structured keys from Basic, Functions, and Calculus pages forward into MathEditor
    func testPhase3StructuredKeysAndNestedFractionAbsorbInScreenModel() async {
        let result = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)

            // 1. Power + Square + Equals: x, xⁿ, 2, →, +, x, x², =, 0
            for key in ["x", "xⁿ", "2", "→", "+", "x", "x²", "=", "0"] {
                model.sendKey(key)
            }
            let powerSnap = model.snapshot

            // 2. Nth-root index navigation + logₐ: AC, ⁿ√, ←, 3, →, 8, →, +, logₐ, 2, →, 8
            model.sendKey("AC")
            for key in ["ⁿ√", "←", "3", "→", "8", "→", "+", "logₐ", "2", "→", "8"] {
                model.sendKey(key)
            }
            let rootAndLogSnap = model.snapshot

            // 3. Integral, Sum, Derivative, and |x| ghost close + nested fraction absorb inside exponent
            model.sendKey("AC")
            for key in ["∫", "0", "→", "1", "→", "x"] {
                model.sendKey(key)
            }
            let integralSnap = model.snapshot

            model.sendKey("AC")
            for key in ["Σ", "→", "→", "k"] {
                model.sendKey(key)
            }
            let sumSnap = model.snapshot

            model.sendKey("AC")
            for key in ["d/dx", "x", "+", "|x|", "y", ")"] {
                model.sendKey(key)
            }
            let derivAndAbsSnap = model.snapshot

            model.sendKey("AC")
            for key in ["x", "xⁿ", "3"] {
                model.sendKey(key)
            }
            let beforeNestedFrac = model.snapshot
            model.sendKey("▭/▭")
            let afterNestedFrac = model.snapshot
            let nestedTransition = AbsorbTransition.detect(before: beforeNestedFrac, after: afterNestedFrac)

            return (powerSnap, rootAndLogSnap, integralSnap, sumSnap, derivAndAbsSnap, nestedTransition)
        }

        XCTAssertEqual(
            result.0.expression,
            [
                .power([.variable("x")], [.number("2")]),
                .operatorSymbol("+"),
                .power([.variable("x")], [.number("2")]),
                .operatorSymbol("="),
                .number("0")
            ]
        )
        XCTAssertEqual(result.0.cursor, Cursor(path: [], position: 5))

        XCTAssertEqual(
            result.1.expression,
            [
                .radical(index: [.number("3")], radicand: [.number("8")]),
                .operatorSymbol("+"),
                .log(base: [.number("2")], argument: [.number("8")])
            ]
        )
        XCTAssertEqual(result.1.cursor, Cursor(path: [CursorPath(atom: 2, slot: .argument)], position: 1))

        XCTAssertEqual(
            result.2.expression,
            [.integral(lower: [.number("0")], upper: [.number("1")], body: [.variable("x")], variable: "x")]
        )
        XCTAssertEqual(result.2.cursor, Cursor(path: [CursorPath(atom: 0, slot: .body)], position: 1))

        XCTAssertEqual(
            result.3.expression,
            [.sum(lower: [], upper: [], body: [.variable("k")])]
        )
        XCTAssertEqual(result.3.cursor, Cursor(path: [CursorPath(atom: 0, slot: .body)], position: 1))

        XCTAssertEqual(
            result.4.expression,
            [
                .derivative(
                    variable: "x",
                    body: [
                        .variable("x"),
                        .operatorSymbol("+"),
                        .abs([.variable("y")], close: .real)
                    ]
                )
            ]
        )
        XCTAssertEqual(result.4.cursor, Cursor(path: [CursorPath(atom: 0, slot: .body)], position: 3))

        XCTAssertNotNil(result.5)
        XCTAssertEqual(result.5?.parentCellPath, [CursorPath(atom: 0, slot: .exponent)])
        XCTAssertEqual(result.5?.absorbedDisplayText, "3")
    }

    // M1 P3-05 Cases 3 & 4 (CalculatorScreenModel headless seam): Trackpad drag updates cursor and ends cleanly without polluting undo stack
    func testP305HeadlessTrackpadDragUpdatesCursorExitsAndPreservesUndoHistory() async {
        let (activeDuringDrag, cursorAfterDrag, activeAfterEnd, snapshotAfterUndo) = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "+", "2", "+", "3"] {
                model.sendKey(key)
            }
            model.handleTrackpad(.began)
            let active = model.isTrackpadActive
            model.handleTrackpad(.moved(dx: -40, dy: 0))
            let movedCursor = model.snapshot.cursor
            model.handleTrackpad(.ended)
            let endedActive = model.isTrackpadActive

            var verifyEditor = model.editor
            verifyEditor.undo()
            return (active, movedCursor, endedActive, verifyEditor.snapshot)
        }

        XCTAssertTrue(activeDuringDrag)
        XCTAssertEqual(cursorAfterDrag, Cursor(path: [], position: 3))
        XCTAssertFalse(activeAfterEnd)
        XCTAssertEqual(
            snapshotAfterUndo.expression,
            [.number("1"), .operatorSymbol("+"), .number("2"), .operatorSymbol("+")]
        )
    }

    // T-P305-04 Cases 1 & 2: moveCursor and headless trackpad notify onStateChange once per actual cursor change
    func testP305MoveCursorAndTrackpadDeduplicateStateNotifications() async {
        let (sameSlotChanges, invalidChanges, movedChanges, trackpadTotalChanges, finalCursor) = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "+", "2", "+", "3"] {
                model.sendKey(key)
            }

            var changes = 0
            model.onStateChange = { changes += 1 }

            // Tapping same slot (@5) and invalid slot (@9) emit 0 state changes
            _ = model.moveCursor(to: Cursor(path: [], position: 5))
            let afterSame = changes
            _ = model.moveCursor(to: Cursor(path: [], position: 9))
            let afterInvalid = changes

            // Moving to @2 emits exactly 1 state change, then return to @5 (+1)
            _ = model.moveCursor(to: Cursor(path: [], position: 2))
            let afterMoved = changes
            _ = model.moveCursor(to: Cursor(path: [], position: 5))

            changes = 0
            model.handleTrackpad(.began) // +1
            model.handleTrackpad(.moved(dx: -5, dy: 0)) // 0 steps -> +0
            model.handleTrackpad(.moved(dx: -40, dy: 0)) // -2 steps -> @3 -> +1
            model.handleTrackpad(.moved(dx: -42, dy: 0)) // still -2 steps -> @3 -> +0
            model.handleTrackpad(.ended) // +1

            return (afterSame, afterInvalid, afterMoved, changes, model.snapshot.cursor)
        }

        XCTAssertEqual(sameSlotChanges, 0)
        XCTAssertEqual(invalidChanges, 0)
        XCTAssertEqual(movedChanges, 1)
        XCTAssertEqual(trackpadTotalChanges, 3)
        XCTAssertEqual(finalCursor, Cursor(path: [], position: 3))
    }

    // T-P305-05 Case 1: Nth-root key routing creates empty index cell, moveCursor enters it without undo pollution, and undo restores empty index
    func testP305NthRootEmptyIndexRoutingAndCursorPlacementPreservesUndoStack() async {
        let idxPath = [CursorPath(atom: 0, slot: .index)]
        let radPath = [CursorPath(atom: 0, slot: .radicand)]

        let (initialSnap, movedToIndex, afterIndexInputSnap, afterUndoSnap) = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            model.sendKey("ⁿ√")
            model.sendKey("8")
            let initial = model.snapshot

            let moved = model.moveCursor(to: Cursor(path: idxPath, position: 0))
            model.sendKey("3")
            let filled = model.snapshot

            var verifyEditor = model.editor
            verifyEditor.undo()
            return (initial, moved, filled, verifyEditor.snapshot)
        }

        XCTAssertEqual(initialSnap.expression, [.radical(index: [], radicand: [.number("8")])])
        XCTAssertEqual(initialSnap.cursor, Cursor(path: radPath, position: 1))
        XCTAssertTrue(movedToIndex)
        XCTAssertEqual(afterIndexInputSnap.expression, [.radical(index: [.number("3")], radicand: [.number("8")])])
        XCTAssertEqual(afterIndexInputSnap.cursor, Cursor(path: idxPath, position: 1))
        XCTAssertEqual(afterUndoSnap.expression, [.radical(index: [], radicand: [.number("8")])])
        XCTAssertEqual(afterUndoSnap.cursor, Cursor(path: idxPath, position: 0))
    }
}

private struct Case3Result: Sendable {
    let wasAnimatingInitially: Bool
    let totalDurationMs: Int
    let initialQueue: [String]
    let isAnimatingAfter: Bool
    let finalQueue: [String]
    let finalSnapshot: EditorSnapshot
}

@MainActor
private func runCase3OnMainActor() async throws -> Case3Result {
    let model = CalculatorScreenModel(enableAnimation: true)
    model.sendKey("3")
    model.sendKey("▭/▭")

    let wasAnimatingInitially = model.animator.isAnimating
    let totalDurationMs = model.animator.totalDurationMs

    model.sendKey("x")
    let initialQueue = model.animator.queuedKeys

    await model.animator.waitForCompletion()

    return Case3Result(
        wasAnimatingInitially: wasAnimatingInitially,
        totalDurationMs: totalDurationMs,
        initialQueue: initialQueue,
        isAnimatingAfter: model.animator.isAnimating,
        finalQueue: model.animator.queuedKeys,
        finalSnapshot: model.snapshot
    )
}
