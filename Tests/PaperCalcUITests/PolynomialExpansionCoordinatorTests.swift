import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class PolynomialExpansionCoordinatorTests: XCTestCase {
    func testInvalidRequestDoesNotReachEngine() async throws {
        actor Calls {
            var count = 0
            func record() { count += 1 }
        }
        let calls = Calls()
        let coordinator = await MainActor.run { PolynomialExpansionCoordinator() }
        let invalid = EditorSnapshot(expression: [.fraction([.number("1")], [.variable("x")])], cursor: Cursor())
        await MainActor.run {
            coordinator.start(invalid) { _ in await calls.record(); return "incorrect" }
        }
        try await Task.sleep(for: .milliseconds(80))
        let count = await calls.count
        XCTAssertEqual(count, 0)
        await MainActor.run {
            XCTAssertEqual(coordinator.state, .failure)
            XCTAssertEqual(coordinator.failure as? PolynomialExpansionCoordinator.Failure, .invalidInput)
        }
    }

    func testEngineFailureIsDistinctFromInvalidInput() async throws {
        enum EngineError: Error { case failed }
        let coordinator = await MainActor.run { PolynomialExpansionCoordinator() }
        let snapshot = EditorSnapshot(expression: [.variable("x")], cursor: Cursor())
        await MainActor.run { coordinator.start(snapshot) { _ in throw EngineError.failed } }
        try await Task.sleep(for: .milliseconds(80))
        await MainActor.run {
            XCTAssertEqual(coordinator.state, .failure)
            XCTAssertEqual(coordinator.failure as? PolynomialExpansionCoordinator.Failure, .engineFailure)
        }
    }

    func testReplacementAndCancellationDiscardLateResults() async throws {
        let coordinator = await MainActor.run { PolynomialExpansionCoordinator(timeout: .seconds(2)) }
        let snapshot = EditorSnapshot(expression: [.variable("x")], cursor: Cursor())
        await MainActor.run {
            coordinator.start(snapshot) { _ in try? await Task.sleep(for: .milliseconds(100)); return "old" }
            coordinator.start(snapshot) { _ in "new" }
        }
        try await Task.sleep(for: .milliseconds(150))
        await MainActor.run {
            XCTAssertEqual(coordinator.state, .success("new"))
            coordinator.start(snapshot) { _ in try? await Task.sleep(for: .milliseconds(100)); return "late" }
            coordinator.cancel()
        }
        try await Task.sleep(for: .milliseconds(150))
        await MainActor.run { XCTAssertEqual(coordinator.state, .idle) }
    }
}
