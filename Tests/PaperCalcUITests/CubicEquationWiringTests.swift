import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class CubicEquationWiringTests: XCTestCase {
    func testRationalFactorWithRadicalsTogglesInRootOrder() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["1/2", "sqrt(2)", "-sqrt(2)"] }) }
        let keys = ["(", "2", "x", "-", "1", ")", "(", "x", "x²", "-", "2", ")", "=", "0", "="]
        await MainActor.run { for key in keys { model.sendKey(key) } }
        for _ in 0..<100 {
            if await MainActor.run(body: { model.calculationResult != nil }) { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = -sqrt(2), 1/2, sqrt(2)")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x ≈ -1.414213562, 0.5, 1.414213562")
            XCTAssertNotNil(model.equationExplanation)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x = -sqrt(2), 1/2, sqrt(2)")
        }
    }

    func testRationalSingleRootCanBeReused() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["1/2"] }) }
        let keys = ["(", "2", "x", "-", "1", ")", "(", "x", "x²", "+", "1", ")", "=", "0", "="]
        await MainActor.run { for key in keys { model.sendKey(key) } }
        for _ in 0..<100 {
            if await MainActor.run(body: { model.calculationResult != nil }) { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = 1/2")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x ≈ 0.5")
            model.toggleCalculationFormat()
            for key in ["AC", "ANS", "+", "1", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "3/2")
        }
    }
    func testBoundRadicalCubicDecimalAndExplanation() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let variables = CalculationVariableStore(fileURL: directory.appendingPathComponent("variables.json"))
        try variables.set("A", value: "2")
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["0", "-sqrt(2)", "sqrt(2)"] }, variableStore: variables) }
        let keys = ["x", "(", "x", "x²", "-", "A", ")", "=", "0", "="]
        await MainActor.run { for key in keys { model.sendKey(key) } }
        for _ in 0..<100 {
            if await MainActor.run(body: { model.calculationResult != nil }) { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = -sqrt(2), 0, sqrt(2)")
            XCTAssertTrue(model.canToggleCalculationFormat)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x ≈ -1.414213562, 0, 1.414213562")
            XCTAssertNotNil(model.equationExplanation)
        }
    }
    func testBoundCubicRootExplanationAndHistoricalAnswer() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let variables = CalculationVariableStore(fileURL: directory.appendingPathComponent("variables.json"))
        let history = CalculationHistoryStore(fileURL: directory.appendingPathComponent("history.json"))
        try variables.set("A", value: "2")
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["2"] }, historyStore: history, variableStore: variables) }
        let keys = ["(", "x", "-", "A", ")", "(", "x", "x²", "+", "1", ")", "=", "0", "="]
        await MainActor.run { for key in keys { model.sendKey(key) } }
        for _ in 0..<100 {
            if await MainActor.run(body: { model.calculationResult != nil }) { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = 2")
            XCTAssertTrue(model.equationExplanation?.contains { $0.contains("精确除法") } == true)
        }
        XCTAssertEqual(try history.load().first?.variableBindings?["A"], "2")
        try variables.set("A", value: "3")
        let restarted = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: history, variableStore: variables) }
        await MainActor.run {
            for key in ["ANS", "+", "1", "="] { restarted.sendKey(key) }
            XCTAssertEqual(restarted.calculationResult, "3")
            for key in ["AC", "ANS", "+", "1", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "3")
        }
    }

    func testBoundCubicDecimalAndHistoricalBinding() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let variables = CalculationVariableStore(fileURL: directory.appendingPathComponent("variables.json"))
        let history = CalculationHistoryStore(fileURL: directory.appendingPathComponent("history.json"))
        try variables.set("A", value: "1")
        let solver: @Sendable (String, String) async throws -> [String] = { _, _ in ["-1", "1/3", "1/2"] }
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: solver, historyStore: history, variableStore: variables) }
        let keys = ["(", "x", "+", "1", ")", "(", "2", "x", "-", "A", ")", "(", "3", "x", "-", "A", ")", "=", "0", "="]
        await MainActor.run { for key in keys { model.sendKey(key) } }
        for _ in 0..<100 {
            if await MainActor.run(body: { model.calculationResult != nil }) { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = -1, 1/3, 1/2")
            XCTAssertTrue(model.canToggleCalculationFormat)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x ≈ -1, 0.3333333333, 0.5")
            XCTAssertNotNil(model.equationExplanation)
        }
        let entry = try XCTUnwrap(history.load().first)
        try variables.set("A", value: "2")
        let restored = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: solver, variableStore: variables) }
        await MainActor.run { restored.restoreHistory(entry); restored.sendKey("=") }
        for _ in 0..<100 {
            if await MainActor.run(body: { restored.calculationResult != nil }) { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        await MainActor.run {
            XCTAssertEqual(restored.calculationResult, "x = -1, 1/3, 1/2")
            XCTAssertTrue(restored.canToggleCalculationFormat)
            restored.toggleCalculationFormat()
            XCTAssertEqual(restored.calculationResult, "x ≈ -1, 0.3333333333, 0.5")
            XCTAssertNotNil(restored.equationExplanation)
        }
    }
    func testSingleCubicRootStoredAsVariableAndRestored() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let variables = CalculationVariableStore(fileURL: directory.appendingPathComponent("variables.json"))
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["2"] }, variableStore: variables) }
        let keys = ["(", "x", "-", "2", ")", "(", "x", "x²", "+", "1", ")", "=", "0", "="]
        await MainActor.run { for key in keys { model.sendKey(key) } }
        for _ in 0..<100 {
            if await MainActor.run(body: { model.calculationResult != nil }) { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = 2")
            for key in ["STO→", "A"] { model.sendKey(key) }
            XCTAssertEqual(model.variableMessage, "已保存 A")
        }
        XCTAssertEqual(try variables.load()["A"], "2")
        let restarted = await MainActor.run { CalculatorScreenModel(enableAnimation: false, variableStore: variables) }
        await MainActor.run {
            for key in ["A", "+", "1", "="] { restarted.sendKey(key) }
            XCTAssertEqual(restarted.calculationResult, "3")
        }
    }

    func testMultipleCubicRootsCannotOverwriteVariable() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let variables = CalculationVariableStore(fileURL: directory.appendingPathComponent("variables.json"))
        try variables.set("A", value: "7")
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["1", "2", "3"] }, variableStore: variables) }
        let keys = ["(", "x", "-", "1", ")", "(", "x", "-", "2", ")", "(", "x", "-", "3", ")", "=", "0", "="]
        await MainActor.run { for key in keys { model.sendKey(key) } }
        for _ in 0..<100 {
            if await MainActor.run(body: { model.calculationResult != nil }) { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = 1, 2, 3")
            for key in ["STO→", "A"] { model.sendKey(key) }
            XCTAssertEqual(model.variableMessage, "没有可保存的结果")
        }
        XCTAssertEqual(try variables.load()["A"], "7")
    }
    func testSingleRealRootCanBeReusedAfterRestart() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let history = CalculationHistoryStore(fileURL: directory.appendingPathComponent("history.json"))
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["2"] }, historyStore: history) }
        let keys = ["(", "x", "-", "2", ")", "(", "x", "-", "2", ")", "(", "x", "-", "2", ")", "=", "0", "="]
        await MainActor.run { for key in keys { model.sendKey(key) } }
        for _ in 0..<100 {
            if await MainActor.run(body: { model.calculationResult != nil }) { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        let result = await MainActor.run { model.calculationResult }
        XCTAssertEqual(result, "x = 2")
        XCTAssertEqual(try history.load().first?.result, "x = 2")
        let restarted = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: history) }
        await MainActor.run {
            model.sendKey("AC")
            model.sendKey("ANS")
            XCTAssertNil(model.answerError)
            for key in ["+", "1", "="] { model.sendKey(key) }
            XCTAssertNil(model.answerError)
            XCTAssertEqual(model.calculationResult, "3")
            for key in ["ANS", "+", "1", "="] { restarted.sendKey(key) }
            XCTAssertNil(restarted.answerError)
            XCTAssertEqual(restarted.calculationResult, "3")
        }
    }

    func testMultipleCubicRootsCannotBecomeOneAnswer() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["1", "2", "3"] }) }
        let keys = ["(", "x", "-", "1", ")", "(", "x", "-", "2", ")", "(", "x", "-", "3", ")", "=", "0", "="]
        await MainActor.run { for key in keys { model.sendKey(key) } }
        for _ in 0..<100 {
            if await MainActor.run(body: { model.calculationResult != nil }) { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = 1, 2, 3")
            model.sendKey("AC")
            model.sendKey("ANS")
            XCTAssertEqual(model.answerError, "此结果暂不支持 ANS")
        }
    }
    func testScaledRadicalCubicKeepsIntegerRootOrder() async throws {
        let x = FormulaNode.variable("x")
        let factor = FormulaNode.paren([x, .operatorSymbol("-"), .number("2")], close: .real)
        let quadratic = FormulaNode.paren([.number("2"), .power([x], [.number("2")]), .operatorSymbol("-"), .number("1")], close: .real)
        let snapshot = EditorSnapshot(expression: [factor, quadratic, .operatorSymbol("="), .number("0")], cursor: Cursor())
        let entry = CalculationHistoryEntry(snapshot: snapshot, formulaText: "(x−2)(2x²−1)=0", result: "", angleUnit: "DEG", displayPrecision: 10)
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["2", "(-1/2)*sqrt(2)", "(1/2)*sqrt(2)"] }) }
        await MainActor.run { model.restoreHistory(entry); model.sendKey("=") }
        for _ in 0..<100 {
            if await MainActor.run(body: { model.calculationResult != nil }) { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = -1/2*sqrt(2), 1/2*sqrt(2), 2")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x ≈ -0.7071067812, 0.7071067812, 2")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x = -1/2*sqrt(2), 1/2*sqrt(2), 2")
        }
    }
    func testRationalCubicDecimalToggleAndExplanation() async throws {
        let x = FormulaNode.variable("x")
        let factors: [FormulaNode] = [
            .paren([x, .operatorSymbol("+"), .number("1")], close: .real),
            .paren([.number("2"), x, .operatorSymbol("-"), .number("1")], close: .real),
            .paren([.number("3"), x, .operatorSymbol("-"), .number("1")], close: .real)
        ]
        let snapshot = EditorSnapshot(expression: factors + [.operatorSymbol("="), .number("0")], cursor: Cursor())
        let entry = CalculationHistoryEntry(snapshot: snapshot, formulaText: "(x+1)(2x−1)(3x−1)=0", result: "", angleUnit: "DEG", displayPrecision: 10)
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["1/2", "-1", "1/3"] }) }
        await MainActor.run { model.restoreHistory(entry); model.sendKey("=") }
        for _ in 0..<100 {
            if await MainActor.run(body: { model.calculationResult != nil }) { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "x = -1, 1/3, 1/2")
            XCTAssertTrue(model.canToggleCalculationFormat)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x ≈ -1, 0.3333333333, 0.5")
            XCTAssertNotNil(model.equationExplanation)
            model.setDisplayPrecision(15)
            XCTAssertEqual(model.calculationResult, "x ≈ -1, 0.333333333333333, 0.5")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "x = -1, 1/3, 1/2")
        }
    }
    func testRadicalCubicFromEditorKeys() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["sqrt(2)", "0", "-sqrt(2)"] }) }
        let keys = ["x", "(", "x", "x²", "-", "2", ")", "=", "0", "="]
        await MainActor.run { for key in keys { model.sendKey(key) } }
        for _ in 0..<100 {
            if let result = await MainActor.run(body: { model.calculationResult }) {
                XCTAssertEqual(result, "x = -sqrt(2), 0, sqrt(2)")
                let steps = await MainActor.run { model.equationExplanation }
                XCTAssertTrue(steps?.contains { $0.contains("精确除法") } == true)
                await MainActor.run {
                    XCTAssertTrue(model.canToggleCalculationFormat)
                    model.toggleCalculationFormat()
                    XCTAssertEqual(model.calculationResult, "x ≈ -1.414213562, 0, 1.414213562")
                    XCTAssertNotNil(model.equationExplanation)
                    model.setDisplayPrecision(30)
                    XCTAssertEqual(model.calculationResult, "x ≈ -1.41421356237309504880168872421, 0, 1.41421356237309504880168872421")
                    model.toggleCalculationFormat()
                    XCTAssertEqual(model.calculationResult, "x = -sqrt(2), 0, sqrt(2)")
                }
                return
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTFail("radical cubic equation did not finish")
    }
    func testCubicFromEditorKeys() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in ["1", "2", "3"] }) }
        let keys = ["(", "x", "-", "1", ")", "(", "x", "-", "2", ")", "(", "x", "-", "3", ")", "=", "0", "="]
        await MainActor.run { for key in keys { model.sendKey(key) } }
        for _ in 0..<100 {
            if let result = await MainActor.run(body: { model.calculationResult }) {
                XCTAssertEqual(result, "x = 1, 2, 3")
                let steps = await MainActor.run { model.equationExplanation }
                XCTAssertTrue(steps?.contains { $0.contains("精确除法") } == true)
                return
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTFail("cubic equation did not finish")
    }
    func testCubicThroughEditorAndRejectsIncompleteBackendRoots() async throws {
        let x = FormulaNode.variable("x")
        func factor(_ number: String) -> FormulaNode { .paren([x, .operatorSymbol("-"), .number(number)], close: .real) }
        let snapshot = EditorSnapshot(expression: [factor("1"), factor("2"), factor("3"), .operatorSymbol("="), .number("0")], cursor: Cursor())
        let entry = CalculationHistoryEntry(snapshot: snapshot, formulaText: "(x−1)(x−2)(x−3)=0", result: "", angleUnit: "DEG", displayPrecision: 10)
        for (returned, expected) in [(["3", "1", "2"], "x = 1, 2, 3"), (["1", "2"], "暂不支持此算式")] {
            let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { _, _ in returned }) }
            await MainActor.run { model.restoreHistory(entry); model.sendKey("=") }
            for _ in 0..<100 {
                if let result = await MainActor.run(body: { model.calculationResult }) {
                    XCTAssertEqual(result, expected)
                    if returned.count != 3 {
                        let steps = await MainActor.run { model.equationExplanation }
                        XCTAssertNil(steps)
                    }
                    break
                }
                try await Task.sleep(for: .milliseconds(20))
            }
            let finalResult = await MainActor.run { model.calculationResult }
            XCTAssertNotNil(finalResult)
        }
    }
}
