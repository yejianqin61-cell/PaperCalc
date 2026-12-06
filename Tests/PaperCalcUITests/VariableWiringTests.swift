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
