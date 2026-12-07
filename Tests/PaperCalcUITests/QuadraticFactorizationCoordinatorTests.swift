import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class QuadraticFactorizationCoordinatorTests: XCTestCase {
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
