import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class MaclaurinSeriesCoordinatorTests: XCTestCase {
    func testDegreePhaseFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["sin", "x", "+", "9", "0"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { MaclaurinSeriesCoordinator() }
        await MainActor.run { coordinator.start(snapshot, order: 2, degrees: true) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("1 - ((π/180)^2/2)×x^2 + O(x^3)")) }
    }
    func testShiftedExponentialFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["eˣ", "2", "x", "+", "1"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { MaclaurinSeriesCoordinator() }
        await MainActor.run { coordinator.start(snapshot, order: 2, degrees: false) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run {
            XCTAssertEqual(coordinator.state, .success("e^(1) + (2×e^(1))×x + (2×e^(1))×x^2 + O(x^3)"))
        }
    }
    func testScaledDegreeSineFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["sin", "2", "x"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { MaclaurinSeriesCoordinator() }
        await MainActor.run { coordinator.start(snapshot, order: 3, degrees: true) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run {
            XCTAssertEqual(coordinator.state, .success("(2×π/180)×x - (4/3×(π/180)^3)×x^3 + O(x^4)"))
        }
    }
    func testScaledExponentialFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["eˣ", "2", "x"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { MaclaurinSeriesCoordinator() }
        await MainActor.run { coordinator.start(snapshot, order: 2, degrees: true) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .success("1 + (2)×x + (2)×x^2 + O(x^3)")) }
    }
    func testDegreeSineFromCalculatorInput() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["sin", "x"] { model.sendKey(key) }
            XCTAssertEqual(model.angleUnit, .deg)
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { MaclaurinSeriesCoordinator() }
        await MainActor.run { coordinator.start(snapshot, order: 3, degrees: true) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run {
            XCTAssertEqual(coordinator.state, .success("(π/180)×x - ((π/180)^3/6)×x^3 + O(x^4)"))
        }
    }
    func testCalculatorInputAndTruncation() async throws {
        let snapshot = await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["eˣ", "x"] { model.sendKey(key) }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { MaclaurinSeriesCoordinator() }
        await MainActor.run { coordinator.start(snapshot, order: 2, degrees: true) }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run {
            XCTAssertEqual(coordinator.state, .success("1 + x + (1/2)×x^2 + O(x^3)"))
            coordinator.start(snapshot, order: 3, degrees: false)
            coordinator.cancel()
        }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(coordinator.state, .idle) }
    }
}
