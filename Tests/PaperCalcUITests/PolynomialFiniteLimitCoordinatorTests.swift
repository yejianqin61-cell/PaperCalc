import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class PolynomialFiniteLimitCoordinatorTests: XCTestCase {
    func testRemovableSingularityThroughCoordinator() async throws {
        let x = FormulaNode.variable("x")
        let expression = EditorSnapshot(expression: [.fraction([.power([x], [.number("2")]), .operatorSymbol("-"), .number("1")], [x, .operatorSymbol("-"), .number("1")])], cursor: Cursor())
        let coordinator = await MainActor.run { PolynomialFiniteLimitCoordinator() }
        await MainActor.run { coordinator.start(expression, approaching: "1") }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("2")) }
    }
    func testCalculationInputFailureAndCancellation() async throws {
        let coordinator = await MainActor.run { PolynomialFiniteLimitCoordinator() }
        let expression = EditorSnapshot(expression: [.power([.variable("x"), .operatorSymbol("+"), .number("1")], [.number("2")])], cursor: Cursor())
        await MainActor.run { coordinator.start(expression, approaching: "1/2") }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run {
            XCTAssertEqual(coordinator.state, .success("9/4"))
            coordinator.start(expression, approaching: "1/0")
        }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run {
            XCTAssertEqual(coordinator.state, .failure)
            coordinator.start(expression, approaching: "2")
            coordinator.cancel()
        }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .idle) }
    }
}
