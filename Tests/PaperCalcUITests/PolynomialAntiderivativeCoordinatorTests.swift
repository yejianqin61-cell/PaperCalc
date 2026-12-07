import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class PolynomialAntiderivativeCoordinatorTests: XCTestCase {
    func testCircularQuadraticRootFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["√", "4", "−", "x", "x²"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("(1/2)×(x×sqrt(4 - x^2) + 4×asin(x/2)) + C")) }
    }
    func testFactorableLogDerivativeFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["(", "2", "x", "+", "3", ")", "▭/▭", "x", "x²", "+", "3", "x", "+", "2"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("ln(|x + 1|) + ln(|x + 2|) + C")) }
    }
    func testReciprocalXTimesShiftedXFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "▭/▭", "x", "(", "x", "+", "1", ")"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("(1/1)×(ln(|x|) - ln(|x + 1|)) + C")) }
    }
    func testShiftedPositiveQuadraticFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "▭/▭", "x", "x²", "+", "4", "x", "+", "5"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("(1/1)×atan((x + 2)/1) + C")) }
    }
    func testPerfectSquareReciprocalFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "▭/▭", "x", "x²", "+", "2", "x", "+", "1"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("-1/(x + 1) + C")) }
    }
    func testLinearOffsetQuadraticFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["(", "x", "+", "1", ")", "▭/▭", "x", "x²", "+", "1"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("(1/2)×ln(x^2 + 1) + (1/1)×atan(x) + C")) }
    }
    func testReciprocalXLogFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "▭/▭", "x", "ln", "x"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("ln(|ln(x)|) + C")) }
    }
    func testCubedSineFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["sin", "2", "x", "→", "xⁿ", "3"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("(1/2)×(-cos(2×x) + (1/3)×cos(2×x)^3) + C")) }
    }
    func testExponentialTimesSineFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["eˣ", "2", "x", "→", "sin", "3", "x"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("e^(2×x)×(2×sin(3×x) - 3×cos(3×x))/(13) + C")) }
    }
    func testCosineTimesSineFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["cos", "3", "x", "→", "sin", "2", "x"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        for (degrees, expected) in [(false, "-(1/10)×cos(5×x) + (1/2)×cos(1×x) + C"), (true, "-(180/(10×π))×cos((5×x)°) + (180/(2×π))×cos((1×x)°) + C")] {
            await MainActor.run { coordinator.start(snapshot, degrees: degrees) }
            try await Task.sleep(for: .milliseconds(100))
            await MainActor.run { XCTAssertEqual(coordinator.state, .success(expected)) }
        }
    }
    func testSineTimesSineFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["sin", "x", "→", "sin", "2", "x"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("(1/2)×sin(1×x) - (1/6)×sin(3×x) + C")) }
    }
    func testSineTimesCosineFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["sin", "2", "x", "→", "cos", "3", "x"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("-(1/10)×cos(5×x) + (1/2)×cos(1×x) + C")) }
    }
    func testDifferenceOfSquaresFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "▭/▭", "x", "x²", "−", "4"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("(1/4)×(ln(|x - 2|) - ln(|x + 2|)) + C")) }
    }
    func testSquaredQuadraticReciprocalFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "▭/▭", "(", "x", "x²", "+", "4", ")", "x²"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("x/(8×(x^2 + 4)) + (1/16)×atan(x/2) + C")) }
    }
    func testSquareTimesSineFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["x", "x²", "sin", "2", "x"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("-(1/(2))×x^2×cos(2×x) + (2/(4))×x×sin(2×x) + (2/(8))×cos(2×x) + C")) }
    }
    func testLinearTimesSineFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["x", "sin", "2", "x"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        for (degrees, expected) in [(false, "-(1/2)×x×cos(2×x) + (1/4)×sin(2×x) + C"), (true, "-(180/(2×π))×x×cos((2×x)°) + (32400/(4×π^2))×sin((2×x)°) + C")] {
            await MainActor.run { coordinator.start(snapshot, degrees: degrees) }
            try await Task.sleep(for: .milliseconds(100))
            await MainActor.run { XCTAssertEqual(coordinator.state, .success(expected)) }
        }
    }
    func testTangentSquaredFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["tan", "x", "→", "x²"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        for (degrees, expected) in [(false, "(1/1)×tan(1×x) - x + C"), (true, "(180/(1×π))×tan((1×x)°) - x + C")] {
            await MainActor.run { coordinator.start(snapshot, degrees: degrees) }
            try await Task.sleep(for: .milliseconds(100))
            await MainActor.run { XCTAssertEqual(coordinator.state, .success(expected)) }
        }
    }
    func testRecentIntegralsFromCalculatorInput() async throws {
        let cases: [([String], String)] = [
            (["1", "▭/▭", "√", "4", "−", "x", "x²"], "asin(x/2) + C"),
            (["√", "1", "+", "x"], "(2/3)×(x + 1)×sqrt(x + 1) + C"),
            (["tanh", "x"], "(1/1)×ln(cosh(1×x)) + C"),
            (["sin", "x", "→", "x²"], "(1/2)×x - (1/4)×sin(2×x) + C"),
            (["x", "√", "1", "+", "x", "x²"], "(1/3)×(x^2 + 1)×sqrt(x^2 + 1) + C"),
            (["x", "▭/▭", "√", "1", "+", "x", "x²"], "sqrt(x^2 + 1) + C")
        ]
        for (keys, expected) in cases {
            let snapshot = await MainActor.run {
                let model = CalculatorScreenModel(enableAnimation: false)
                for key in keys { model.sendKey(key) }
                return model.graphSnapshot
            }
            let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
            for degrees in [false, true] {
                await MainActor.run { coordinator.start(snapshot, degrees: degrees) }
                try await Task.sleep(for: .milliseconds(100))
                let result = keys[0] == "sin" && degrees ? "(1/2)×x - (45/(1×π))×sin((2×x)°) + C" : expected
                await MainActor.run { XCTAssertEqual(coordinator.state, .success(result), "keys: \(keys)") }
            }
        }
        let incomplete = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            model.sendKey("tanh")
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(incomplete) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .failure) }
    }
    func testPolynomialTimesExponentialFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["x", "eˣ", "2", "x"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("e^(2×x)×((1/2)×x - (1/4)) + C")) }
    }
    func testPowerTimesNaturalLogarithmFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["x", "ln", "x"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("(1/2)×x^2×ln(x) - (1/4)×x^2 + C")) }
    }
    func testNaturalLogarithmFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["ln", "2", "x"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        for degrees in [false, true] {
            await MainActor.run { coordinator.start(snapshot, degrees: degrees) }
            try await Task.sleep(for: .milliseconds(100))
            await MainActor.run { XCTAssertEqual(coordinator.state, .success("x×ln(2×x) - x + C")) }
        }
    }
    func testCubicNumeratorOverPositiveQuadraticFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["x", "xⁿ", "3", "→", "▭/▭", "1", "+", "x", "x²"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        for degrees in [false, true] {
            await MainActor.run { coordinator.start(snapshot, degrees: degrees) }
            try await Task.sleep(for: .milliseconds(100))
            await MainActor.run { XCTAssertEqual(coordinator.state, .success("(1/2)×x^2 - (1/2)×ln(x^2 + 1) + C")) }
        }
    }
    func testQuadraticNumeratorOverPositiveQuadraticFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["x", "x²", "▭/▭", "1", "+", "x", "x²"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        for degrees in [false, true] {
            await MainActor.run { coordinator.start(snapshot, degrees: degrees) }
            try await Task.sleep(for: .milliseconds(100))
            await MainActor.run { XCTAssertEqual(coordinator.state, .success("x - atan(x) + C")) }
        }
    }
    func testLinearNumeratorOverPositiveQuadraticFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["x", "▭/▭", "4", "+", "x", "x²"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        for degrees in [false, true] {
            await MainActor.run { coordinator.start(snapshot, degrees: degrees) }
            try await Task.sleep(for: .milliseconds(100))
            await MainActor.run { XCTAssertEqual(coordinator.state, .success("(1/2)×ln(x^2 + 4) + C")) }
        }
    }
    func testReciprocalPositiveQuadraticFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "▭/▭", "4", "+", "x", "x²"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        for degrees in [false, true] {
            await MainActor.run { coordinator.start(snapshot, degrees: degrees) }
            try await Task.sleep(for: .milliseconds(100))
            await MainActor.run { XCTAssertEqual(coordinator.state, .success("(1/2)×atan(x/2) + C")) }
        }
    }
    func testFractionalPowerFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["x", "xⁿ", "▭/▭", "3", "→", "2"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("(2/5)×x^2×sqrt(x) + C")) }
    }
    func testSquareRootFormsFromCalculatorInput() async throws {
        for (keys, expected) in [(["√", "x"], "(2/3)×x×sqrt(x) + C"), (["1", "÷", "√", "x"], "2×sqrt(x) + C")] {
            let snapshot = await MainActor.run {
                let model = CalculatorScreenModel(enableAnimation: false)
                for key in keys { model.sendKey(key) }
                return model.graphSnapshot
            }
            let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
            await MainActor.run { coordinator.start(snapshot) }
            try await Task.sleep(for: .milliseconds(100))
            await MainActor.run { XCTAssertEqual(coordinator.state, .success(expected)) }
        }
    }
    func testExplicitFirstPowerFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "÷", "x", "xⁿ", "1"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("ln(|x|) + C")) }
    }
    func testReciprocalSquareFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "÷", "x", "x²"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("-1/x + C")) }
    }
    func testReciprocalFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "÷", "x"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("ln(|x|) + C")) }
    }
    func testFactorChainFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["2", "×", "sin", "x", "→", "÷", "3"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("(2/3)×(-cos(x)) + C")) }
    }
    func testCompositeTrigonometricCalculatorInputInBothAngleModes() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["2", "sin", "x", "→", "+", "x"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot, degrees: false) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("((2)×(-cos(x))) + ((1/2)×x^2) + C")) }
        await MainActor.run { coordinator.start(snapshot, degrees: true) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("((2)×(-(180/π)×cos((x)°))) + ((1/2)×x^2) + C")) }
    }

    func testTrigonometricDivisionByZeroFromCalculatorInputFails() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["sin", "x", "→", "÷", "0"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run {
            guard case .failure = coordinator.state else { return XCTFail("Expected division by zero to fail, got \(coordinator.state)") }
        }
    }
    func testLinearExponentialFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["eˣ", "2", "x", "+", "1"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("(1/2)×e^((2)×x + 1) + C")) }
    }
    func testCalculatorInputAndCancellation() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["3", "x", "x²"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialAntiderivativeCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run {
            XCTAssertEqual(coordinator.state, .success("x^3 + C"))
            coordinator.start(snapshot)
            coordinator.cancel()
        }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .idle) }
    }
}
