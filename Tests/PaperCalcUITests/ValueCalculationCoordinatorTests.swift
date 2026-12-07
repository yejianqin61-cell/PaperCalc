import XCTest
@testable import PaperCalcUI

final class ValueCalculationCoordinatorTests: XCTestCase {
    func testReplacementAndCancellationIgnoreLateResults() async throws {
        let coordinator = await MainActor.run { ValueCalculationCoordinator<Int>(timeout: .seconds(2)) }
        await MainActor.run {
            coordinator.start(1) { value in try? await Task.sleep(for: .milliseconds(100)); return value }
            coordinator.start(2) { $0 }
        }
        try await Task.sleep(for: .milliseconds(150))
        await MainActor.run {
            guard case let .success(value) = coordinator.state else { return XCTFail("missing replacement") }
            XCTAssertEqual(value, 2)
            coordinator.start(3) { value in try? await Task.sleep(for: .milliseconds(100)); return value }
            coordinator.cancel()
        }
        try await Task.sleep(for: .milliseconds(150))
        await MainActor.run { guard case .idle = coordinator.state else { return XCTFail("cancelled result published") } }
    }
    func testTimeoutCancelsWorkerAndRejectsResult() async throws {
        let coordinator = await MainActor.run { ValueCalculationCoordinator<Int>(timeout: .milliseconds(30)) }
        let started = expectation(description: "started")
        let cancelled = expectation(description: "cancelled")
        await MainActor.run {
            coordinator.start(7) { value in
                started.fulfill()
                do { try await Task.sleep(for: .seconds(10)) } catch { cancelled.fulfill() }
                return value
            }
        }
        await fulfillment(of: [started, cancelled], timeout: 2)
        try await Task.sleep(for: .milliseconds(40))
        await MainActor.run { guard case .timedOut = coordinator.state else { return XCTFail("timeout not retained") } }
    }
    func testBinomialSnapshotPreservesPrecisionAndRejectsLateResult() async throws {
        let coordinator = await MainActor.run { ValueCalculationCoordinator<BinomialModel>() }
        var input = BinomialModel()
        input.setTrials("1"); input.setSuccesses("1"); input.setProbability("1/3"); input.setDisplayPrecision(20)
        await MainActor.run {
            coordinator.start(input) { snapshot in var result = snapshot; result.calculate(); return result }
        }
        try await Task.sleep(for: .milliseconds(50))
        await MainActor.run {
            guard case var .success(result) = coordinator.state else { return XCTFail("missing binomial result") }
            XCTAssertEqual(result.result, "1/3")
            XCTAssertEqual(result.expectedValue, "1/3")
            result.toggleFormat()
            XCTAssertEqual(result.result, "≈0.33333333333333333333")
            coordinator.start(input) { snapshot in
                try? await Task.sleep(for: .milliseconds(100))
                var result = snapshot; result.calculate(); return result
            }
            coordinator.cancel()
        }
        try await Task.sleep(for: .milliseconds(150))
        await MainActor.run { guard case .idle = coordinator.state else { return XCTFail("cancelled binomial result published") } }
    }
    func testComplexSnapshotAndLateResultCancellation() async throws {
        let coordinator = await MainActor.run { ValueCalculationCoordinator<ComplexCalculatorModel>() }
        var input = ComplexCalculatorModel()
        input.setOperation(.complexSquareRoot)
        input.setValue("3", field: .realA)
        input.setValue("-4", field: .imaginaryA)
        await MainActor.run {
            coordinator.start(input) { snapshot in var result = snapshot; result.calculate(); return result }
        }
        try await Task.sleep(for: .milliseconds(50))
        await MainActor.run {
            guard case let .success(result) = coordinator.state else { return XCTFail("missing complex result") }
            XCTAssertEqual(result.result, "2 - i")
            coordinator.start(input) { snapshot in
                try? await Task.sleep(for: .milliseconds(100))
                var result = snapshot; result.calculate(); return result
            }
            coordinator.cancel()
        }
        try await Task.sleep(for: .milliseconds(150))
        await MainActor.run { guard case .idle = coordinator.state else { return XCTFail("cancelled complex result published") } }
    }
    func testVectorSnapshotAndLateResultCancellation() async throws {
        let coordinator = await MainActor.run { ValueCalculationCoordinator<VectorCalculatorModel>() }
        var vector = VectorCalculatorModel()
        vector.setOperation(.magnitude)
        for (index, value) in ["3", "4", "0"].enumerated() { vector.setValue(value, vector: .a, index: index) }
        await MainActor.run {
            coordinator.start(vector) { snapshot in var result = snapshot; result.calculate(); return result }
        }
        try await Task.sleep(for: .milliseconds(50))
        await MainActor.run {
            guard case let .success(result) = coordinator.state else { return XCTFail("missing vector result") }
            XCTAssertEqual(result.result, "5")
            coordinator.start(vector) { snapshot in
                try? await Task.sleep(for: .milliseconds(100))
                var result = snapshot; result.calculate(); return result
            }
            coordinator.cancel()
        }
        try await Task.sleep(for: .milliseconds(150))
        await MainActor.run { guard case .idle = coordinator.state else { return XCTFail("cancelled vector result published") } }
    }
    func testMatrixSnapshotCalculation() async throws {
        let coordinator = await MainActor.run { ValueCalculationCoordinator<MatrixCalculatorModel>() }
        var matrix = MatrixCalculatorModel()
        matrix.setShape(.a, rows: 1, columns: 1)
        matrix.setValue("2", matrix: .a, row: 0, column: 0)
        matrix.setOperation(.inverse)
        await MainActor.run {
            coordinator.start(matrix) { snapshot in var result = snapshot; result.calculate(); return result }
        }
        try await Task.sleep(for: .milliseconds(50))
        await MainActor.run {
            guard case let .success(result) = coordinator.state else { return XCTFail("missing matrix result") }
            XCTAssertEqual(result.result, [["1/2"]])
        }
    }
}
