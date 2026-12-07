import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class AnswerWiringTests: XCTestCase {
    func testPiAnswerFormsAndMalformedHistory() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let snapshot = EditorSnapshot(expression: [.number("1")], cursor: Cursor())
        for text in ["π", "-π", "3π/2", "-π/2"] {
            let store = CalculationHistoryStore(fileURL: root.appendingPathComponent(UUID().uuidString))
            try store.append(CalculationHistoryEntry(snapshot: snapshot, formulaText: "1", result: text, angleUnit: "DEG", displayPrecision: 10))
            let restored = await MainActor.run { () -> EditorSnapshot in
                let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
                model.sendKey("ANS")
                XCTAssertNil(model.answerError)
                return model.snapshot
            }
            XCTAssertEqual(try ExactCalculation.piMultiple(for: restored).piMultipleExact, text)
        }
        for text in ["π/0", "3π/2garbage", "ππ", "1π"] {
            let store = CalculationHistoryStore(fileURL: root.appendingPathComponent(UUID().uuidString))
            try store.append(CalculationHistoryEntry(snapshot: snapshot, formulaText: "1", result: text, angleUnit: "DEG", displayPrecision: 10))
            await MainActor.run {
                let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
                model.sendKey("ANS")
                XCTAssertNotNil(model.answerError)
                XCTAssertTrue(model.snapshot.expression.isEmpty)
            }
        }
    }
    func testVerifiedQuadraticDoubleRootIsReusableAcrossRestart() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let first = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, _ in
                expression == "((1)*x**2+(-2)*x+(1))" ? ["1"] : []
            }, historyStore: store)
        }
        await MainActor.run { for key in ["x", "x²", "-", "2", "x", "+", "1", "=", "0", "="] { first.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(try store.load().first?.result, "x = 1")
        let reopened = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run {
            for key in ["ANS", "+", "1", "="] { reopened.sendKey(key) }
            XCTAssertEqual(reopened.calculationResult, "2")
        }
    }

    func testInvalidQuadraticHistoryCannotSupplyAnswer() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let snapshot = EditorSnapshot(expression: [square, .operatorSymbol("-"), .number("2"), x, .operatorSymbol("+"), .number("1"), .operatorSymbol("="), .number("0")], cursor: Cursor())
        try store.append(CalculationHistoryEntry(snapshot: snapshot, formulaText: "x²-2x+1=0", result: "x = 2", angleUnit: "DEG", displayPrecision: 10))
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            model.sendKey("ANS")
            XCTAssertTrue(model.snapshot.expression.isEmpty)
            XCTAssertNotNil(model.answerError)
        }
        let multiple = EditorSnapshot(expression: [square, .operatorSymbol("="), .number("4")], cursor: Cursor())
        try store.append(CalculationHistoryEntry(snapshot: multiple, formulaText: "x²=4", result: "x = 2", angleUnit: "DEG", displayPrecision: 10))
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            model.sendKey("ANS")
            XCTAssertTrue(model.snapshot.expression.isEmpty)
            XCTAssertNotNil(model.answerError)
        }
    }

    func testVerifiedEquationRootIsReusableAcrossRestart() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let first = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["1/2"] }, historyStore: store) }
        await MainActor.run { for key in ["2", "x", "+", "3", "=", "4", "="] { first.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(try store.load().first?.result, "x = 1/2")
        let reopened = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        let storage = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: store) }
        await MainActor.run {
            for key in ["AC", "ANS", "+", "1", "="] { first.sendKey(key) }
            XCTAssertEqual(first.calculationResult, "3/2")
            for key in ["ANS", "+", "1", "="] { reopened.sendKey(key) }
            XCTAssertEqual(reopened.calculationResult, "3/2")
            for key in ["STO→", "A", "AC", "A", "="] { storage.sendKey(key) }
            XCTAssertEqual(storage.calculationResult, "1/2")
        }
    }

    func testMismatchedHistoryEquationRootIsNotReusable() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let snapshot = EditorSnapshot(expression: [.number("2"), .variable("x"), .operatorSymbol("+"), .number("3"), .operatorSymbol("="), .number("4")], cursor: Cursor())
        try store.append(CalculationHistoryEntry(snapshot: snapshot, formulaText: "2x+3=4", result: "x = 5", angleUnit: "DEG", displayPrecision: 10))
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            model.sendKey("ANS")
            XCTAssertTrue(model.snapshot.expression.isEmpty)
            XCTAssertNotNil(model.answerError)
        }
    }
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

    func testApproximateAnswerSurvivesRestartWithInternalPrecision() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let first = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousTrigonometric: { _, _, _, _ in
                "1.234567890123456789012345678901234567890"
            }, historyStore: store)
        }
        await MainActor.run { for key in ["sin", "1", "="] { first.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(80))
        XCTAssertEqual(try store.load().first?.approximateValue, "1.234567890123456789012345678901234567890")
        let reopened = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                program == "#1.234567890123456789012345678901234567890,~,#1,+" ? "2.234567890123456789012345678901234567890" : "999"
            }, historyStore: store)
        }
        await MainActor.run { for key in ["ANS", "+", "1", "="] { reopened.sendKey(key) } }
        await waitForCalculationState { reopened.calculationResult == "≈2.23456789" }
        await MainActor.run { XCTAssertEqual(reopened.calculationResult, "≈2.23456789") }
    }

    func testScientificApproximateAnswerKeepsSignAndExponent() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let entry = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number("1")], cursor: Cursor()), formulaText: "1", result: "≈-0.00001234", angleUnit: "DEG", displayPrecision: 10, approximateValue: "-1.234e-5")
        try store.append(entry)
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                program == "#1.234,N,#10,#5,N,P,*,~,#1,+" ? "0.99998766" : "999"
            }, historyStore: store)
        }
        await MainActor.run { for key in ["ANS", "+", "1", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "≈0.99998766" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈0.99998766") }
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
