import XCTest
@testable import PaperCalcUI

final class AsyncFactorialTests: XCTestCase {
    private nonisolated static func blockingFactorial(_ value: Int) -> String {
        Thread.sleep(forTimeInterval: 0.15)
        return "done"
    }

    func testBlockingBackendDoesNotBlockInput() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousFactorial: { value in
                Self.blockingFactorial(value)
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["2", "1", "n!"] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(20))
        let isLoading = await MainActor.run { model.isCalculationLoading }
        XCTAssertTrue(isLoading)
        await MainActor.run { model.sendKey("AC"); model.sendKey("2") }
        await waitForCalculationState { model.calculationPreview != nil }
        await MainActor.run { XCTAssertEqual(model.calculationPreview, "2") }
    }

    func testPendingEqualsAndResult() async throws {
        let (gate, release) = AsyncStream<Void>.makeStream()
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousFactorial: { _ in
                var iterator = gate.makeAsyncIterator()
                _ = await iterator.next()
                return "51090942171709440000"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run {
            for key in ["2", "1", "n!", "="] { model.sendKey(key) }
            XCTAssertNil(model.calculationResult)
        }
        await waitForCalculationState { model.isCalculationLoading }
        await MainActor.run { XCTAssertTrue(model.isCalculationLoading) }
        release.finish()
        await waitForCalculationState { model.calculationResult == "51090942171709440000" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "51090942171709440000") }
    }

    func testInputChangeAndCancellationDiscardOldResult() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousFactorial: { _ in
                try? await Task.sleep(for: .milliseconds(90))
                return "stale"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run {
            for key in ["2", "1", "n!", "="] { model.sendKey(key) }
            model.sendKey("AC")
            model.sendKey("2")
        }
        await waitForCalculationState { model.calculationPreview != nil }
        await MainActor.run { XCTAssertEqual(model.calculationPreview, "2"); XCTAssertNil(model.calculationResult) }
        await MainActor.run {
            for key in ["AC", "2", "1", "n!"] { model.sendKey(key) }
            model.cancelCalculation()
        }
        try await Task.sleep(for: .milliseconds(120))
        await MainActor.run { XCTAssertNil(model.calculationPreview); XCTAssertFalse(model.isCalculationLoading) }
    }

    func testTimeoutDoesNotPublishLateResult() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousFactorial: { _ in
                try? await Task.sleep(for: .milliseconds(90))
                return "late"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .milliseconds(20)))
        }
        await MainActor.run { for key in ["2", "1", "n!", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult != nil }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "计算超时") }
    }
}
