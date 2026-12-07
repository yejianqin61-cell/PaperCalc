import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class NumericExponentialIntegralWiringTests: XCTestCase {
    func testExponentialIntegralHistoryAndAnswerSurviveRestart() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let first = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run { for key in ["∫", "0", "→", "1", "→", "eˣ", "x"] { first.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(try store.load().isEmpty)
        await MainActor.run { first.sendKey("=") }
        try await Task.sleep(for: .milliseconds(100))
        let entries = try store.load()
        XCTAssertEqual(entries.count, 1)
        let entry = try XCTUnwrap(entries.first)
        XCTAssertEqual(entry.result, "≈1.718281828")
        let saved = try XCTUnwrap(entry.approximateValue)
        XCTAssertEqual(try XCTUnwrap(Double(saved)), 1.7182818284590452, accuracy: 1e-14)
        let expectedProgram = "#\(saved),~,#1,+"
        let reopened = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                program == expectedProgram ? "2.71828182845905" : "999"
            }, historyStore: store)
        }
        await MainActor.run { for key in ["ANS", "+", "1", "="] { reopened.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(reopened.calculationResult, "≈2.718281828") }
    }
    func testExponentialIntegralFromEditor() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run { for key in ["∫", "0", "→", "1", "→", "eˣ", "x", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈1.718281828") }
    }
}
