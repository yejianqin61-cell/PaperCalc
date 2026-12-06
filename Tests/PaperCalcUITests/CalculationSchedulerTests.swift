import XCTest
@testable import PaperCalcUI
import MathEditorCore

final class CalculationSchedulerTests: XCTestCase {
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
        let scheduler = await MainActor.run { CalculationScheduler(loadingDelay: .milliseconds(10), timeout: .seconds(1)) }
        await MainActor.run {
            scheduler.start { try await Task.sleep(for: .milliseconds(70)); return "done" }
            XCTAssertEqual(scheduler.state, .working)
        }
        try await Task.sleep(for: .milliseconds(35))
        await MainActor.run { XCTAssertEqual(scheduler.state, .loading) }
        try await Task.sleep(for: .milliseconds(100))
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
