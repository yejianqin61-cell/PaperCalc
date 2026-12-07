import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class PolynomialAntiderivativeCoordinatorTests: XCTestCase {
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
