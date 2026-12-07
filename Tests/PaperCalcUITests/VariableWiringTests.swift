import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class VariableWiringTests: XCTestCase {
    func testTrigonometricGraphUsesHistoricalBindingsAndAngleMode() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationVariableStore(fileURL: root.appendingPathComponent("variables.json"))
        try store.set("A", value: "3")
        let source = EditorSnapshot(expression: [.function("sin", [.variable("A"), .variable("x")], close: .real)], cursor: Cursor())
        let entry = CalculationHistoryEntry(snapshot: source, formulaText: "sin(Ax)", result: "", angleUnit: "RAD", displayPrecision: 10, variableBindings: ["A": "2"])
        try await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, variableStore: store)
            model.restoreHistory(entry)
            XCTAssertEqual(model.angleUnit, .rad)
            XCTAssertEqual(model.snapshot.expression, source.expression)
            let graph = try XCTUnwrap(TrigonometricGraph(snapshot: model.graphSnapshot, degrees: model.angleUnit == .deg))
            XCTAssertEqual(graph.value(at: .pi / 4), 1, accuracy: 1e-12)
            XCTAssertEqual(model.snapshot.expression, source.expression)
        }
    }
    func testGraphHistoryComparisonKeepsSavedBindings() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let variables = CalculationVariableStore(fileURL: root.appendingPathComponent("variables.json"))
        let history = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        try variables.set("A", value: "5")
        let source = EditorSnapshot(expression: [.variable("A"), .variable("x"), .operatorSymbol("+"), .number("1")], cursor: Cursor())
        try history.append(CalculationHistoryEntry(snapshot: source, formulaText: "Ax+1", result: "", angleUnit: "DEG", displayPrecision: 10, variableBindings: ["A": "2"]))
        try await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: history, variableStore: variables)
            let comparison = try XCTUnwrap(model.latestGraphComparison())
            XCTAssertEqual(comparison.formula, "Ax+1")
            XCTAssertEqual(comparison.polynomial.value(at: 4), 9)
            XCTAssertTrue(model.snapshot.expression.isEmpty)
        }
    }
    func testGraphHistorySkipsUnsupportedEntriesAndUsesNewestSupportedBindings() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let history = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let variables = CalculationVariableStore(fileURL: root.appendingPathComponent("variables.json"))
        try variables.set("A", value: "9")
        let source = EditorSnapshot(expression: [.variable("A"), .variable("x")], cursor: Cursor())
        try history.append(CalculationHistoryEntry(snapshot: source, formulaText: "older", result: "", angleUnit: "DEG", displayPrecision: 10, variableBindings: ["A": "2"]))
        try history.append(CalculationHistoryEntry(snapshot: source, formulaText: "newer", result: "", angleUnit: "DEG", displayPrecision: 10, variableBindings: ["A": "3"]))
        let unsupported = EditorSnapshot(expression: [.fraction([.number("1")], [.variable("x")])], cursor: Cursor())
        try history.append(CalculationHistoryEntry(snapshot: unsupported, formulaText: "1/x", result: "", angleUnit: "DEG", displayPrecision: 10))
        try await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: history, variableStore: variables)
            let comparison = try XCTUnwrap(model.latestGraphComparison())
            XCTAssertEqual(comparison.formula, "newer")
            XCTAssertEqual(comparison.polynomial.value(at: 2), 6)
            XCTAssertTrue(model.snapshot.expression.isEmpty)
        }
    }
    func testGraphHistoryWithoutBindingsDoesNotUseCurrentVariable() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let variables = CalculationVariableStore(fileURL: root.appendingPathComponent("variables.json"))
        let history = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        try variables.set("A", value: "5")
        let source = EditorSnapshot(expression: [.variable("A"), .variable("x")], cursor: Cursor())
        try history.append(CalculationHistoryEntry(snapshot: source, formulaText: "Ax", result: "", angleUnit: "DEG", displayPrecision: 10))
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: history, variableStore: variables)
            XCTAssertNil(model.latestGraphComparison())
        }
    }
    func testGraphUsesCurrentAndHistoricalExactVariables() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationVariableStore(fileURL: root.appendingPathComponent("variables.json"))
        try store.set("A", value: "3/2")
        let source = EditorSnapshot(expression: [.variable("A"), .variable("x"), .operatorSymbol("+"), .number("1")], cursor: Cursor())
        let entry = CalculationHistoryEntry(snapshot: source, formulaText: "Ax+1", result: "", angleUnit: "DEG", displayPrecision: 10, variableBindings: ["A": "2"])
        try await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, variableStore: store)
            model.restoreHistory(entry)
            let historical = try PolynomialGraph(snapshot: model.graphSnapshot)
            XCTAssertEqual(historical.value(at: 4), 9)
            XCTAssertEqual(model.snapshot.expression, source.expression)
            model.sendKey("+")
            model.sendKey("1")
            let current = try PolynomialGraph(snapshot: model.graphSnapshot)
            XCTAssertEqual(current.value(at: 4), 8)
            XCTAssertFalse(model.isUsingHistoricalVariables)
        }
    }
    func testGraphRejectsMissingOrApproximateBindings() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationVariableStore(fileURL: root.appendingPathComponent("variables.json"))
        try store.set("A", value: "≈1.25")
        try await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, variableStore: store)
            for key in ["A", "x"] { model.sendKey(key) }
            XCTAssertThrowsError(try PolynomialGraph(snapshot: model.graphSnapshot))
            model.sendKey("AC")
            for key in ["B", "x"] { model.sendKey(key) }
            XCTAssertThrowsError(try PolynomialGraph(snapshot: model.graphSnapshot))
        }
    }
    func testIgnoredDecimalKeepsRestoredVariableBindings() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let variables = CalculationVariableStore(fileURL: root.appendingPathComponent("variables.json"))
        try variables.set("A", value: "5")
        let snapshot = EditorSnapshot(expression: [.variable("A"), .operatorSymbol("+"), .number("1.2")], cursor: Cursor(position: 3))
        let entry = CalculationHistoryEntry(snapshot: snapshot, formulaText: "A+1.2", result: "16/5", angleUnit: "DEG", displayPrecision: 10, variableBindings: ["A": "2"])
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, variableStore: variables)
            model.restoreHistory(entry)
            XCTAssertTrue(model.isUsingHistoricalVariables)
            XCTAssertEqual(model.calculationPreview, "16/5")
            model.sendKey(".")
            XCTAssertTrue(model.isUsingHistoricalVariables)
            XCTAssertEqual(model.calculationPreview, "16/5")
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "16/5")
        }
    }
    func testStoreRecallAndClearAcrossRestart() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationVariableStore(fileURL: root.appendingPathComponent("variables.json"))
        await MainActor.run {
            let first = CalculatorScreenModel(enableAnimation: false, variableStore: store)
            for key in ["−", "2", "/", "3", "=", "STO→", "A"] { first.sendKey(key) }
            let reopened = CalculatorScreenModel(enableAnimation: false, variableStore: store)
            for key in ["3", "*", "RCL", "A", "="] { reopened.sendKey(key) }
            XCTAssertEqual(reopened.calculationResult, "-2")
            for key in ["Clr", "A", "AC", "RCL", "A"] { reopened.sendKey(key) }
            XCTAssertTrue(reopened.snapshot.expression.isEmpty)
            XCTAssertNotNil(reopened.variableMessage)
        }
        XCTAssertTrue(try store.load().isEmpty)
    }

    func testMissingValueAndNormalSymbolInput() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["RCL", "F"] { model.sendKey(key) }
            XCTAssertTrue(model.snapshot.expression.isEmpty)
            XCTAssertNotNil(model.variableMessage)
            model.sendKey("A")
            XCTAssertEqual(model.snapshot.expression, [.variable("A")])
        }
    }

    func testBoundSymbolEvaluatesAndRemainsEditable() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["2", "=", "STO→", "A", "AC", "A", "+", "3"] { model.sendKey(key) }
            XCTAssertEqual(model.calculationPreview, "5")
            XCTAssertEqual(model.snapshot.expression.first, .variable("A"))
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "5")
            for key in ["STO→", "A"] { model.sendKey(key) }
            XCTAssertEqual(model.calculationPreview, "8")
            for key in ["Clr", "A"] { model.sendKey(key) }
            XCTAssertNil(model.calculationPreview)
            XCTAssertEqual(model.snapshot.expression.first, .variable("A"))
        }
    }

    func testBoundFractionInNestedFormulaAndRestart() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationVariableStore(fileURL: root.appendingPathComponent("variables.json"))
        try store.set("B", value: "-2/3")
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, variableStore: store)
            for key in ["(", "B", "+", "1", ")", "*", "3", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "1")
        }
    }

    func testUnboundSymbolStillEntersRelation() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["A", "="] { model.sendKey(key) }
            XCTAssertEqual(model.snapshot.expression, [.variable("A"), .operatorSymbol("=")])
        }
    }

    func testBoundLargeVariableUsesAsyncAndHistoryKeepsSymbol() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let variables = CalculationVariableStore(fileURL: root.appendingPathComponent("variables.json"))
        let history = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        try variables.set("A", value: "51090942171709440000")
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousExactIntegerProgram: { program in
                try await Task.sleep(for: .milliseconds(20))
                return program == "#51090942171709440000,#1,+" ? "51090942171709440001" : "wrong"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)), historyStore: history, variableStore: variables)
        }
        await MainActor.run { for key in ["A", "+", "1", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "51090942171709440001" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "51090942171709440001") }
        let entry = try XCTUnwrap(history.load().first)
        XCTAssertEqual(entry.formulaText, "A+1")
        XCTAssertEqual(entry.snapshot.expression.first, .variable("A"))
    }

    func testHistoryRestoreUsesSavedVariablesUntilEdited() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let variables = CalculationVariableStore(fileURL: root.appendingPathComponent("variables.json"))
        let history = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        try variables.set("A", value: "2")
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: history, variableStore: variables)
            for key in ["A", "+", "3", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "5")
        }
        let entry = try XCTUnwrap(history.load().first)
        try variables.set("A", value: "5")
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: history, variableStore: variables)
            model.restoreHistory(entry)
            XCTAssertEqual(model.calculationPreview, "5")
            XCTAssertTrue(model.isUsingHistoricalVariables)
            XCTAssertEqual(model.snapshot.expression.first, .variable("A"))
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "5")
            for key in ["+", "1"] { model.sendKey(key) }
            XCTAssertFalse(model.isUsingHistoricalVariables)
            XCTAssertEqual(model.calculationPreview, "9")
        }
        XCTAssertEqual(try variables.load()["A"], "5")
        XCTAssertEqual(try history.load().first?.variableBindings?["A"], "2")
    }

    func testLegacyHistoryUsesCurrentVariables() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let variables = CalculationVariableStore(fileURL: root.appendingPathComponent("variables.json"))
        try variables.set("A", value: "5")
        let entry = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.variable("A")], cursor: Cursor()), formulaText: "A", result: "2", angleUnit: "DEG", displayPrecision: 10)
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, variableStore: variables)
            model.restoreHistory(entry)
            XCTAssertEqual(model.calculationPreview, "5")
            XCTAssertFalse(model.isUsingHistoricalVariables)
        }
    }

    func testClearingVariableCancelsStaleAsyncResult() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let variables = CalculationVariableStore(fileURL: root.appendingPathComponent("variables.json"))
        let history = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        try variables.set("A", value: "51090942171709440000")
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousExactIntegerProgram: { _ in
                try? await Task.sleep(for: .milliseconds(40)); return "stale"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)), historyStore: history, variableStore: variables)
        }
        await MainActor.run { for key in ["A", "+", "1", "=", "Clr", "A"] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertNil(model.calculationPreview); XCTAssertNil(model.calculationResult) }
        XCTAssertTrue(try history.load().isEmpty)
    }

    func testRecallInsideParenthesesCanBeUndone() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["2", "=", "STO→", "B", "AC", "(", "RCL", "B", "undo"] { model.sendKey(key) }
            XCTAssertEqual(model.snapshot.expression, [.paren([], close: .ghost)])
        }
    }

    func testFailedStoreKeepsExistingFileAndReportsFailure() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("variables.json")
        let invalid = Data("{\"version\":999,\"values\":{}}".utf8)
        try invalid.write(to: url)
        let store = CalculationVariableStore(fileURL: url)
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, variableStore: store)
            for key in ["4", "=", "STO→", "A"] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "4")
            XCTAssertEqual(model.variableMessage, "变量存储或读取失败")
        }
        XCTAssertEqual(try Data(contentsOf: url), invalid)
    }

    func testApproximateVariableKeepsInternalValueAndProvenance() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let variables = CalculationVariableStore(fileURL: root.appendingPathComponent("variables.json"))
        let history = CalculationHistoryStore(fileURL: root.appendingPathComponent("history.json"))
        let raw = "1.234567890123456789012345678901234567890"
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                program == "#1.234567890123456789012345678901234567890,~,#1,+" ? "2.234567890123456789012345678901234567890" : "999"
            }, asynchronousTrigonometric: { _, _, _, _ in raw }, historyStore: history, variableStore: variables)
        }
        await MainActor.run { for key in ["sin", "1", "="] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(80))
        await MainActor.run { for key in ["STO→", "A", "AC", "A", "+", "1", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "≈2.23456789" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "≈2.23456789") }
        XCTAssertEqual(try variables.load()["A"], "≈" + raw)
        XCTAssertEqual(try history.load().first?.variableBindings?["A"], "≈" + raw)
        let reopened = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                program == "#1.234567890123456789012345678901234567890,~,#1,+" ? "2.234567890123456789012345678901234567890" : "999"
            }, variableStore: variables)
        }
        await MainActor.run { for key in ["RCL", "A", "+", "1", "="] { reopened.sendKey(key) } }
        await waitForCalculationState { reopened.calculationResult == "≈2.23456789" }
        await MainActor.run { XCTAssertEqual(reopened.calculationResult, "≈2.23456789") }
    }

    func testHistoricalApproximateBindingsRemainFrozenUntilEdit() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let variables = CalculationVariableStore(fileURL: root.appendingPathComponent("variables.json"))
        try variables.set("A", value: "≈2.5")
        let entry = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.variable("A")], cursor: Cursor()), formulaText: "A", result: "≈1.25", angleUnit: "DEG", displayPrecision: 10, variableBindings: ["A": "≈1.25"], approximateValue: "1.25")
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                if program == "#1.25,~" { return "1.25" }
                if program == "#2.5,~,#1,+" { return "3.5" }
                return "999"
            }, variableStore: variables)
        }
        await MainActor.run { model.restoreHistory(entry) }
        await waitForCalculationState { model.calculationPreview == "≈1.25" }
        await MainActor.run {
            XCTAssertEqual(model.calculationPreview, "≈1.25")
            XCTAssertTrue(model.isUsingHistoricalVariables)
            for key in ["+", "1"] { model.sendKey(key) }
        }
        await waitForCalculationState { model.calculationPreview == "≈3.5" }
        await MainActor.run { XCTAssertEqual(model.calculationPreview, "≈3.5"); XCTAssertFalse(model.isUsingHistoricalVariables) }
        XCTAssertEqual(try variables.load()["A"], "≈2.5")
    }

    func testVariableFileMigratesBetweenExactAndApproximateVersions() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("variables.json")
        try Data("{\"version\":1,\"values\":{\"A\":\"2\"}}".utf8).write(to: url)
        let store = CalculationVariableStore(fileURL: url)
        XCTAssertEqual(try store.load()["A"], "2")
        try store.set("B", value: "≈-1.25e-5")
        let migrated = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        XCTAssertEqual(migrated["version"] as? Int, 2)
        XCTAssertEqual(try store.load()["B"], "≈-1.25e-5")
        try store.clear("B")
        let exact = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        XCTAssertEqual(exact["version"] as? Int, 1)
        XCTAssertEqual(try store.load()["A"], "2")
        let malformed = Data("{\"version\":1,\"values\":{\"A\":\"≈2\"}}".utf8)
        try malformed.write(to: url)
        XCTAssertThrowsError(try store.load())
        XCTAssertThrowsError(try store.set("B", value: "3"))
        XCTAssertEqual(try Data(contentsOf: url), malformed)
    }

    func testAllSlotsOverwriteAndInvalidValues() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationVariableStore(fileURL: root.appendingPathComponent("variables.json"))
        for (index, name) in ["A", "B", "C", "D", "E", "F"].enumerated() { try store.set(name, value: String(index)) }
        XCTAssertEqual(try store.load().count, 6)
        try store.set("A", value: "-7/3")
        XCTAssertEqual(try store.load()["A"], "-7/3")
        for value in ["≈NaN", "≈1e1001", "1/0", "1.5", "√2", String(repeating: "1", count: 129)] {
            XCTAssertThrowsError(try store.set("A", value: value))
        }
        XCTAssertThrowsError(try store.set("G", value: "1"))
        XCTAssertEqual(try store.load()["A"], "-7/3")
        try store.clear("A")
        XCTAssertNil(try store.load()["A"])
        XCTAssertEqual(try store.load().count, 5)
    }

    func testCorruptVariableFileIsNotOverwritten() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("variables.json")
        let original = Data("invalid".utf8)
        try original.write(to: url)
        let store = CalculationVariableStore(fileURL: url)
        XCTAssertThrowsError(try store.set("A", value: "1"))
        XCTAssertEqual(try Data(contentsOf: url), original)
    }
}
