import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class VariableWiringTests: XCTestCase {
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

    func testAllSlotsOverwriteAndInvalidValues() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = CalculationVariableStore(fileURL: root.appendingPathComponent("variables.json"))
        for (index, name) in ["A", "B", "C", "D", "E", "F"].enumerated() { try store.set(name, value: String(index)) }
        XCTAssertEqual(try store.load().count, 6)
        try store.set("A", value: "-7/3")
        XCTAssertEqual(try store.load()["A"], "-7/3")
        for value in ["≈2", "1/0", "1.5", "√2", String(repeating: "1", count: 129)] {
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
