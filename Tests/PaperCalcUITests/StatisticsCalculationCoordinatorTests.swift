import XCTest
@testable import PaperCalcUI

final class StatisticsCalculationCoordinatorTests: XCTestCase {
    func testReplacementAndCancellationDiscardLateResults() async throws {
        let coordinator = await MainActor.run { StatisticsCalculationCoordinator(timeout: .seconds(2)) }
        var old = StatisticsModel(); old.setInput("1")
        var new = StatisticsModel(); new.setInput("2")
        await MainActor.run {
            coordinator.start(old) { snapshot in
                try? await Task.sleep(for: .milliseconds(100))
                var result = snapshot; result.calculate(); return result
            }
            coordinator.start(new)
        }
        try await Task.sleep(for: .milliseconds(150))
        await MainActor.run {
            guard case let .success(result) = coordinator.state else { return XCTFail("new result missing") }
            XCTAssertEqual(result.result?.mean, "2")
            coordinator.start(old) { snapshot in
                try? await Task.sleep(for: .milliseconds(100))
                var result = snapshot; result.calculate(); return result
            }
            coordinator.cancel()
        }
        try await Task.sleep(for: .milliseconds(150))
        await MainActor.run { guard case .idle = coordinator.state else { return XCTFail("cancelled result published") } }
    }

    func testTimeoutCancelsAndDiscardsLateResult() async throws {
        let coordinator = await MainActor.run { StatisticsCalculationCoordinator(timeout: .milliseconds(30)) }
        let started = expectation(description: "worker started")
        let cancelled = expectation(description: "worker cancelled")
        var input = StatisticsModel(); input.setInput("3")
        await MainActor.run {
            coordinator.start(input) { snapshot in
                started.fulfill()
                do { try await Task.sleep(for: .seconds(10)) }
                catch { cancelled.fulfill() }
                var result = snapshot; result.calculate(); return result
            }
        }
        await fulfillment(of: [started, cancelled], timeout: 2)
        try await Task.sleep(for: .milliseconds(40))
        await MainActor.run { guard case .timedOut = coordinator.state else { return XCTFail("timeout not retained") } }
    }
}
