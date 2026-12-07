import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class NumericIntegralCancellationTests: XCTestCase {
    private func expensiveExponentialIntegral() -> EditorSnapshot {
        let x = FormulaNode.variable("x")
        let term = FormulaNode.power([x, .operatorSymbol("+"), .number("1")], [.number("16")])
        let sum = (0..<50).flatMap { $0 == 0 ? [term] : [.operatorSymbol("+"), term] }
        let body: [FormulaNode] = [.power([.variable("e")], [.paren(sum, close: .real)])]
        return EditorSnapshot(expression: [.integral(lower: [.number("0")], upper: [.number("1")], body: body, variable: "x")], cursor: Cursor())
    }

    func testSchedulerTimeoutCancelsExponentialValidation() async throws {
        let snapshot = expensiveExponentialIntegral()
        XCTAssertTrue(NumericExponentialIntegral.isCandidate(snapshot))
        let started = expectation(description: "exponential validation started")
        let cancelled = expectation(description: "exponential validation observed cancellation")
        let scheduler = await MainActor.run { CalculationScheduler(loadingDelay: .seconds(1), timeout: .milliseconds(5)) }
        await MainActor.run {
            scheduler.start {
                started.fulfill()
                do {
                    while true {
                        do { _ = try NumericExponentialIntegral.evaluate(snapshot) }
                        catch ExactCalculation.Failure.unsupported { continue }
                    }
                } catch is CancellationError {
                    cancelled.fulfill()
                    throw CancellationError()
                }
            }
        }
        await fulfillment(of: [started, cancelled], timeout: 2)
        try await Task.sleep(for: .milliseconds(20))
        await MainActor.run { XCTAssertEqual(scheduler.state, .timedOut) }
    }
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
