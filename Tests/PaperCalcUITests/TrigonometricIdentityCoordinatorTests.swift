import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class TrigonometricIdentityCoordinatorTests: XCTestCase {
    func testTangentSquareFromKeyboardPreservesDomain() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "+", "tan", "x", ")", "x²"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { TrigonometricIdentityCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(150))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("1/(cos(x)^2)；cos(x) ≠ 0"), "snapshot: \(snapshot)") }
    }

    func testLogSumFromKeyboardPreservesDomain() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["ln", "x", "→", "+", "ln", "x", "→"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { TrigonometricIdentityCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(150))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("(2)×ln(x)；x > 0"), "snapshot: \(snapshot)") }
    }

    func testTangentProductFromKeyboardPreservesDomain() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["tan", "x", ")", "×", "cos", "x", ")"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { TrigonometricIdentityCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(150))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("sin(x)；cos(x) ≠ 0"), "snapshot: \(snapshot)") }
    }

    func testProductDoubleAngleFromKeyboard() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["sin", "x", ")", "×", "cos", "x", ")"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { TrigonometricIdentityCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(150))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("(1/2)×sin((2)×x)"), "snapshot: \(snapshot)") }
    }

    func testConstantRadicalFromKeyboard() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["√", "8", "→"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { TrigonometricIdentityCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(150))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("(2)×sqrt(2)"), "snapshot: \(snapshot)") }
    }

    func testRadicalIdentityFromKeyboard() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["√", "x", "x²", "→"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { TrigonometricIdentityCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(150))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("|x|"), "snapshot: \(snapshot)") }
    }

    func testExponentialLogFromKeyboardPreservesDomain() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["eˣ", "ln", "x", ")", "→"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { TrigonometricIdentityCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(150))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("x；x > 0"), "snapshot: \(snapshot)") }
    }

    func testDoubleAngleFromKeyboard() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["cos", "4", "x", ")", "+", "2", "sin", "2", "x", ")", "x²"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { TrigonometricIdentityCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(150))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("1"), "snapshot: \(snapshot)") }
    }
    func testIdentityFromKeyboard() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["sin", "2", "x", ")", "x²", "+", "cos", "2", "x", ")", "x²"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { TrigonometricIdentityCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(150))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("1"), "snapshot: \(snapshot)") }
    }
}
