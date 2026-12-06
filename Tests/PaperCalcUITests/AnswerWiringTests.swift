import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class AnswerWiringTests: XCTestCase {
    func testExactAnswerSurvivesRestartAndMaintainsPrecedence() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        await MainActor.run {
            let first = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            for key in ["1", "/", "3", "="] { first.sendKey(key) }
            let reopened = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            for key in ["2", "*", "ANS", "="] { reopened.sendKey(key) }
            XCTAssertEqual(reopened.calculationResult, "2/3")
        }
    }

    func testMissingAndUnsupportedAnswersDoNotInsert() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            model.sendKey("ANS")
            XCTAssertTrue(model.snapshot.expression.isEmpty)
            XCTAssertNotNil(model.answerError)
            for key in ["1", "/", "0", "="] { model.sendKey(key) }
            model.sendKey("AC"); model.sendKey("ANS")
            XCTAssertTrue(model.snapshot.expression.isEmpty)
        }
    }

    func testSaveFailurePreservesPreviousAnswer() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("history.json")
        let store = CalculationHistoryStore(fileURL: url)
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run { for key in ["2", "="] { model.sendKey(key) } }
        let invalid = Data("unreadable".utf8)
        try invalid.write(to: url)
        await MainActor.run {
            for key in ["AC", "3", "=", "AC", "ANS", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "2")
            XCTAssertNotNil(model.historyError)
        }
        XCTAssertEqual(try Data(contentsOf: url), invalid)
    }

    func testUnsupportedApproximateAnswerIsNotInserted() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousFactorial: { _ in
                try await Task.sleep(for: .milliseconds(20)); return "≈1.23"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["2", "1", "n!", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(60))
        await MainActor.run {
            model.sendKey("AC"); model.sendKey("ANS")
            XCTAssertTrue(model.snapshot.expression.isEmpty)
            XCTAssertNotNil(model.answerError)
        }
    }

    func testNegativeAnswerIsGroupedForMultiplication() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["−", "2", "=", "AC", "3", "*", "ANS", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "-6")
        }
    }

    func testAnswerInsertIsUndoableInsideNestedExpression() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["−", "2", "=", "AC", "(", "ANS", "undo"] { model.sendKey(key) }
            XCTAssertEqual(model.snapshot.expression, [.paren([], close: .ghost)])
        }
    }
}
