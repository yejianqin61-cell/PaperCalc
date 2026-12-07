import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class NumericIntegralCancellationTests: XCTestCase {
    private func expensiveIntegral() -> EditorSnapshot {
        let body: [FormulaNode] = [.function("sin", [.number("16"), .variable("x"), .operatorSymbol("+"), .number("1.1")], close: .real)]
        return EditorSnapshot(expression: [.integral(lower: [.number("9000")], upper: [.number("10000")], body: body, variable: "x")], cursor: Cursor())
    }

    func testCancellationReachesRunningIntegrator() async throws {
        let snapshot = expensiveIntegral()
        let started = expectation(description: "integration started")
        let cancelled = expectation(description: "integrator observed cancellation")
        let task = Task.detached {
            started.fulfill()
            do {
                while true { _ = try NumericTrigonometricIntegral.evaluate(snapshot, degrees: false) }
            } catch is CancellationError {
                cancelled.fulfill()
            } catch {
                XCTFail("unexpected error: \(error)")
            }
        }
        await fulfillment(of: [started], timeout: 2)
        try await Task.sleep(for: .milliseconds(2))
        task.cancel()
        await fulfillment(of: [cancelled], timeout: 2)
        await task.value
    }

    func testSchedulerTimeoutCancelsRealIntegrator() async throws {
        let snapshot = expensiveIntegral()
        let started = expectation(description: "integration started")
        let cancelled = expectation(description: "timed-out integrator stopped")
        let scheduler = await MainActor.run { CalculationScheduler(loadingDelay: .seconds(1), timeout: .milliseconds(5)) }
        await MainActor.run {
            scheduler.start {
                started.fulfill()
                do { while true { _ = try NumericTrigonometricIntegral.evaluate(snapshot, degrees: false) } }
                catch is CancellationError { cancelled.fulfill(); throw CancellationError() }
            }
        }
        await fulfillment(of: [started, cancelled], timeout: 2)
        try await Task.sleep(for: .milliseconds(20))
        await MainActor.run { XCTAssertEqual(scheduler.state, .timedOut) }
    }
}
