import XCTest
@testable import PaperCalcUI
import MathEditorCore

final class CalculationSchedulerTests: XCTestCase {
    func testSuccessObserverRunsWithoutSelfCancellation() async throws {
        let completed = expectation(description: "success observer")
        let scheduler = await MainActor.run { CalculationScheduler() }
        await MainActor.run {
            scheduler.onStateChange = { state in
                guard state == .success("done") else { return }
                XCTAssertFalse(withUnsafeCurrentTask { $0?.isCancelled ?? false })
                let snapshot = EditorSnapshot(expression: [.variable("x")], cursor: Cursor())
                do { _ = try PolynomialIntegral.coefficients(for: snapshot) }
                catch { XCTFail("success observer could not verify result: \(error)") }
                completed.fulfill()
            }
            scheduler.start { "done" }
        }
        await fulfillment(of: [completed], timeout: 2)
    }
    func testCancellationReachesRunningWorkerForEachExitPath() async throws {
        for exit in ["replace", "cancel", "timeout"] {
            let started = expectation(description: "worker started: \(exit)")
            let cancelled = expectation(description: "worker cancelled: \(exit)")
            let scheduler = await MainActor.run {
                CalculationScheduler(loadingDelay: .seconds(1), timeout: exit == "timeout" ? .milliseconds(300) : .seconds(3))
            }
            await MainActor.run {
                scheduler.start {
                    started.fulfill()
                    do { try await Task.sleep(for: .seconds(10)) }
                    catch is CancellationError { cancelled.fulfill(); throw CancellationError() }
                    return "unexpected"
                }
            }
            await fulfillment(of: [started], timeout: 2)
            await MainActor.run {
                if exit == "replace" { scheduler.start { "replacement" } }
                if exit == "cancel" { scheduler.cancel() }
            }
            await fulfillment(of: [cancelled], timeout: 2)
            try await Task.sleep(for: .milliseconds(30))
            await MainActor.run {
                switch exit {
                case "replace": XCTAssertEqual(scheduler.state, .success("replacement"))
                case "cancel": XCTAssertEqual(scheduler.state, .idle)
                default: XCTAssertEqual(scheduler.state, .timedOut)
                }
            }
        }
    }

    func testRetainsCurrentFailureAndIgnoresStaleFailure() async throws {
        let scheduler = await MainActor.run { CalculationScheduler() }
        await MainActor.run { scheduler.start { throw ExactCalculation.Failure.divisionByZero } }
        try await Task.sleep(for: .milliseconds(40))
        await MainActor.run {
            XCTAssertEqual(scheduler.state, .failure)
            XCTAssertEqual(scheduler.failure as? ExactCalculation.Failure, .divisionByZero)
            scheduler.start { try? await Task.sleep(for: .milliseconds(80)); throw ExactCalculation.Failure.undefined }
            scheduler.start { "new" }
        }
        try await Task.sleep(for: .milliseconds(110))
        await MainActor.run { XCTAssertEqual(scheduler.state, .success("new")); XCTAssertNil(scheduler.failure) }
    }

    func testFailureAndReentrantCancellation() async throws {
        enum ExampleFailure: Error { case expected }
        let scheduler = await MainActor.run { CalculationScheduler() }
        await MainActor.run { scheduler.start { throw ExampleFailure.expected } }
        try await Task.sleep(for: .milliseconds(40))
        await MainActor.run { XCTAssertEqual(scheduler.state, .failure) }
        await MainActor.run {
            scheduler.onStateChange = { state in
                if state == .working { scheduler.cancel() }
            }
            scheduler.start { "must not publish" }
            XCTAssertEqual(scheduler.state, .idle)
        }
        try await Task.sleep(for: .milliseconds(40))
        await MainActor.run { XCTAssertEqual(scheduler.state, .idle) }
    }

    func testSuccessAndLoading() async throws {
        let (gate, release) = AsyncStream<Void>.makeStream()
        let scheduler = await MainActor.run { CalculationScheduler(loadingDelay: .milliseconds(10), timeout: .seconds(1)) }
        await MainActor.run {
            scheduler.start {
                var iterator = gate.makeAsyncIterator()
                _ = await iterator.next()
                return "done"
            }
            XCTAssertEqual(scheduler.state, .working)
        }
        await waitForCalculationState { scheduler.state == .loading }
        await MainActor.run { XCTAssertEqual(scheduler.state, .loading) }
        release.finish()
        await waitForCalculationState { scheduler.state == .success("done") }
        await MainActor.run { XCTAssertEqual(scheduler.state, .success("done")) }
    }

    func testReplacementRejectsOldResultEvenIfCancellationIgnored() async throws {
        let scheduler = await MainActor.run { CalculationScheduler(loadingDelay: .seconds(1), timeout: .seconds(2)) }
        await MainActor.run {
            scheduler.start { try? await Task.sleep(for: .milliseconds(100)); return "old" }
            scheduler.start { "new" }
        }
        try await Task.sleep(for: .milliseconds(140))
        await MainActor.run { XCTAssertEqual(scheduler.state, .success("new")) }
    }

    func testTimeoutAndExplicitCancellationRejectLateResults() async throws {
        let scheduler = await MainActor.run { CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .milliseconds(25)) }
        await MainActor.run { scheduler.start { try? await Task.sleep(for: .milliseconds(100)); return "late" } }
        try await Task.sleep(for: .milliseconds(75))
        await MainActor.run { XCTAssertEqual(scheduler.state, .timedOut) }
        await MainActor.run {
            scheduler.start { try? await Task.sleep(for: .milliseconds(100)); return "cancelled" }
            scheduler.cancel()
            XCTAssertEqual(scheduler.state, .idle)
        }
        try await Task.sleep(for: .milliseconds(80))
        await MainActor.run { XCTAssertEqual(scheduler.state, .idle) }
    }
}
