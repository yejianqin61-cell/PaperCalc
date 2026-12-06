import XCTest
@testable import PaperCalcUI

final class CalculationSchedulerTests: XCTestCase {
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
