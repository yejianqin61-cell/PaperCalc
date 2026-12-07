import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class RationalCancellationCoordinatorTests: XCTestCase {
    func testCalculatorInputPreservesExcludedPoint() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["(", "x", "x²", "−", "4", ")", "▭/▭", "x", "−", "2"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { RationalCancellationCoordinator() }
        await MainActor.run { coordinator.start(snapshot) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("x + 2；x ≠ 2")) }
    }
}
