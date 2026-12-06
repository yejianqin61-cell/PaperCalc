import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class SymbolicDerivativeWiringTests: XCTestCase {
    func testEditorDerivativeSchedulesAndCommitsResult() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let history = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, variable in
                XCTAssertEqual(variable, "x")
                return expression == "(x^2)" ? "2*x" : "1"
            }, historyStore: history)
        }
        await MainActor.run { for key in ["d/dx", "x", "x²", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(80))
        await MainActor.run { XCTAssertEqual(model.calculationResult, "2*x") }
        let entry = try XCTUnwrap(history.load().first)
        XCTAssertEqual(entry.result, "2*x")
        guard case .derivative = entry.snapshot.expression.first else { return XCTFail("expected original derivative") }
    }

    func testEmptyAndUnsupportedDerivativeDoNotEnterRelation() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { _, _ in XCTFail("unsupported expression"); return "" })
            model.sendKey("d/dx")
            XCTAssertEqual(model.diagnostics.first?.kind, .missingOperand)
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "请补齐算式")
            model.sendKey("sin")
            model.sendKey("x")
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "暂不支持此算式")
            XCTAssertEqual(model.snapshot.expression.count, 1)
        }
    }

    func testNestedDerivativeOutsideSupportedScopeShowsUnsupported() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { _, _ in XCTFail("nested derivative is unsupported"); return "" })
            for key in ["1", "+", "d/dx", "x", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "暂不支持此算式")
            XCTAssertEqual(model.snapshot.expression.count, 3)
        }
    }

    func testCancelledDerivativeCannotReplaceNewFormula() async throws {
        let started = expectation(description: "derivative started")
        let returned = expectation(description: "old derivative returned")
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, _ in
                guard expression == "(x^2)" else { return "1" }
                started.fulfill()
                try? await Task.sleep(for: .milliseconds(200))
                returned.fulfill()
                return "old"
            })
        }
        await MainActor.run { for key in ["d/dx", "x", "x²", "="] { model.sendKey(key) } }
        await fulfillment(of: [started], timeout: 2)
        await MainActor.run { for key in ["AC", "3"] { model.sendKey(key) } }
        await fulfillment(of: [returned], timeout: 2)
        try await Task.sleep(for: .milliseconds(30))
        await MainActor.run { XCTAssertEqual(model.calculationPreview, "3"); XCTAssertNil(model.calculationResult) }
    }
}
