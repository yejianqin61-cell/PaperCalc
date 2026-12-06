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
