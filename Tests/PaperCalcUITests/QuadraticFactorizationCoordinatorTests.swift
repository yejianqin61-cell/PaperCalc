import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class QuadraticFactorizationCoordinatorTests: XCTestCase {
    func testRepeatedFactorsFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["x", "xⁿ", "4", "→", "−", "1"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { QuadraticFactorizationCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(150))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("(x - 1)×(x + 1)×((1)×x^2 + (1))"), "snapshot: \(snapshot)") }
    }
    func testQuarticIdentityFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["x", "xⁿ", "4", "→", "+", "4"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { QuadraticFactorizationCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("(x^2 - (2)×x + 2)×(x^2 + (2)×x + 2)"), "snapshot: \(snapshot)") }
    }
    func testCubicFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["x", "x²", "×", "x", "−", "1"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { QuadraticFactorizationCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("(x - 1)×((1)×x^2 + (1)×x + (1))")) }
    }
    func testRationalRootsFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["6", "x", "x²", "−", "5", "x", "+", "1"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { QuadraticFactorizationCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("(x - (1/2))×((6)×x + (-2))")) }
    }
    func testFactorFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["x", "x²", "−", "1"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { QuadraticFactorizationCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("(x - 1)×((1)×x + (1))")) }
    }
}
