import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class PolynomialFiniteLimitCoordinatorTests: XCTestCase {
    func testSineRatioFromCalculatorKeys() async throws {
        let coordinator = await MainActor.run { PolynomialFiniteLimitCoordinator() }
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["sin", "x", ")", "▭/▭", "x"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        await MainActor.run { coordinator.start(snapshot, approaching: "0", degrees: false) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("1"), "\(snapshot)") }
    }
    func testSineRatioWithGhostCloseFromCalculatorKeys() async throws {
        let coordinator = await MainActor.run { PolynomialFiniteLimitCoordinator() }
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["sin", "x", "→", "▭/▭", "x"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        guard snapshot.expression.count == 1, case let .fraction(top, _) = snapshot.expression[0],
              top.count == 1, case .function("sin", _, .ghost) = top[0] else {
            return XCTFail("expected ghost-close sine fraction: \(snapshot)")
        }
        await MainActor.run { coordinator.start(snapshot, approaching: "0", degrees: false) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("1"), "\(snapshot)") }
    }
    func testSineLimitRespectsCapturedAngleMode() async throws {
        let x = FormulaNode.variable("x")
        let snapshot = EditorSnapshot(expression: [.fraction([.function("sin", [x], close: .real)], [x])], cursor: Cursor())
        let coordinator = await MainActor.run { PolynomialFiniteLimitCoordinator() }
        await MainActor.run { coordinator.start(snapshot, approaching: "0", degrees: true) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run {
            XCTAssertEqual(coordinator.state, .success("π/180"))
            coordinator.start(snapshot, approaching: "0", degrees: false)
        }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("1")) }
    }
    func testEditorInputUsesCapturedVariableBinding() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let variables = CalculationVariableStore(fileURL: directory.appendingPathComponent("variables.json"))
        try variables.set("A", value: "2")
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, variableStore: variables)
            for key in ["(", "x", "+", "A", ")", "x²"] { model.sendKey(key) }
            XCTAssertNotEqual(model.snapshot, model.graphSnapshot)
            return model.graphSnapshot
        }
        try variables.set("A", value: "3")
        let coordinator = await MainActor.run { PolynomialFiniteLimitCoordinator() }
        await MainActor.run { coordinator.start(snapshot, approaching: "1") }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("9")) }
    }
    func testPoleAndOutOfRangeMessages() async throws {
        let x = FormulaNode.variable("x")
        let coordinator = await MainActor.run { PolynomialFiniteLimitCoordinator() }
        let pole = EditorSnapshot(expression: [.fraction([.number("1")], [x])], cursor: Cursor())
        await MainActor.run { coordinator.start(pole, approaching: "0") }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run {
            XCTAssertEqual(coordinator.failureMessage, "该点不存在有限极限（极点）。")
            let square = EditorSnapshot(expression: [.power([x], [.number("2")])], cursor: Cursor())
            coordinator.start(square, approaching: "4000000000")
        }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.failureMessage, "计算超出精确支持范围。") }
    }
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
