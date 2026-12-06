import XCTest
import Foundation
import MathEditorCore
@testable import PaperCalcUI

final class FiniteSumWiringTests: XCTestCase {
    func testEditorFiniteSum() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let history = CalculationHistoryStore(fileURL: folder.appendingPathComponent("history.json"))
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: history) }
        await MainActor.run { for key in ["Σ", "k", "=", "1", "→", "3", "→", "k", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertEqual(model.calculationResult, "6") }
        XCTAssertEqual(try history.load().first?.result, "6")
    }
}
