import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class WarningAsyncCalculationTests: XCTestCase {
    func testWarningDoesNotBlockAsyncSubmission() async throws {
        let (gate, release) = AsyncStream<Void>.makeStream()
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { _ in
                var iterator = gate.makeAsyncIterator()
                _ = await iterator.next()
                return "-8.5"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run {
            for key in ["-", "3", "x²", "+", "sin", "1", "→", "="] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .ambiguousNegativePower)
            XCTAssertNil(model.calculationResult)
        }
        await waitForCalculationState { model.isCalculationLoading }
        await MainActor.run { XCTAssertTrue(model.isCalculationLoading) }
        release.finish()
        await waitForCalculationState { model.calculationResult == "≈-8.5" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈-8.5") }
    }

    func testWarningDoesNotAllowCancelledResultToReappear() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let history = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { _ in
                try? await Task.sleep(for: .milliseconds(70))
                return "-8.5"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)), historyStore: history)
        }
        await MainActor.run {
            for key in ["-", "3", "x²", "+", "sin", "1", "→", "="] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .ambiguousNegativePower)
            model.cancelCalculation()
        }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run {
            XCTAssertNil(model.calculationResult)
            XCTAssertNil(model.calculationPreview)
        }
        XCTAssertTrue(try history.load().isEmpty)
    }
}
