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

    func testAnswerInsertIsUndoableInsideNestedExpression() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["−", "2", "=", "AC", "(", "ANS", "undo"] { model.sendKey(key) }
            XCTAssertEqual(model.snapshot.expression, [.paren([], close: .ghost)])
        }
    }
}
