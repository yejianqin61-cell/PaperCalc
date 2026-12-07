import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class FormulaDiagnosticWiringTests: XCTestCase {
    func testZeroSquaredDenominatorFromCalculatorInput() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "▭/▭", "0", "x²"] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .zeroDenominator)
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "分母不能为零")
            model.locateFirstDiagnostic()
            XCTAssertEqual(model.snapshot.cursor.path.last?.slot, .denominator)
        }
    }
    func testRepairDoesNotTurnMissingExponentIntoDivisionByZero() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["0", "xⁿ", "(−)"] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .missingOperand)
            XCTAssertFalse(model.canFillMissingOperandWithOne)
            let before = model.snapshot
            model.fillMissingOperandWithOne()
            XCTAssertEqual(model.snapshot, before)
        }
    }
    func testFillMissingOperandIsUndoableAndUpdatesPreview() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["2", "+"] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .missingOperand)
            XCTAssertTrue(model.canFillMissingOperandWithOne)
            model.fillMissingOperandWithOne()
            XCTAssertFalse(model.canFillMissingOperandWithOne)
            XCTAssertTrue(model.diagnostics.isEmpty)
            XCTAssertEqual(model.calculationPreview, "3")
            model.sendKey("undo")
            XCTAssertEqual(model.diagnostics.first?.kind, .missingOperand)
            XCTAssertTrue(model.canFillMissingOperandWithOne)
        }
    }

    func testUndoRepairRestoresOriginalCursor() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["2", "+"] { model.sendKey(key) }
            XCTAssertTrue(model.moveCursor(to: Cursor(position: 0)))
            let before = model.snapshot
            XCTAssertTrue(model.canFillMissingOperandWithOne)
            model.fillMissingOperandWithOne()
            model.sendKey("undo")
            XCTAssertEqual(model.snapshot, before)
        }
    }

    func testRepairDoesNotRestoreStaleAsyncResult() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousFactorial: { _ in
                try? await Task.sleep(for: .milliseconds(40)); return "stale"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run {
            for key in ["2", "1", "n!", "=", "+"] { model.sendKey(key) }
            XCTAssertTrue(model.canFillMissingOperandWithOne)
            model.fillMissingOperandWithOne()
        }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run { XCTAssertNotEqual(model.calculationResult, "stale") }
    }

    func testFillMissingFractionDenominatorAndRejectOtherDiagnostic() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["2", "▭/▭"] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .missingOperand)
            XCTAssertTrue(model.canFillMissingOperandWithOne)
            model.fillMissingOperandWithOne()
            XCTAssertEqual(model.calculationPreview, "2")
            model.sendKey("AC")
            for key in ["1", "/", "0"] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .zeroDenominator)
            XCTAssertFalse(model.canFillMissingOperandWithOne)
            let before = model.snapshot
            model.fillMissingOperandWithOne()
            XCTAssertEqual(model.snapshot, before)
        }
    }
    func testNestedPowerWarningPreservesPreviewAndSubmission() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["2", "xⁿ", "3", "xⁿ", "2"] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .nestedPower)
            XCTAssertEqual(model.calculationPreview, "512")
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "512")
        }
    }
    func testNegativePowerWarningDoesNotBlockPreviewOrSubmission() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["-", "3", "x²"] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .ambiguousNegativePower)
            XCTAssertEqual(model.calculationPreview, "-9")
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "-9")
        }
    }
    func testFractionZeroPercentDenominatorIsLocated() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "▭/▭", "0", "%", "="] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .zeroDenominator)
            XCTAssertEqual(model.calculationResult, "分母不能为零")
            model.locateFirstDiagnostic()
            XCTAssertEqual(model.snapshot.cursor.path.last?.slot, .denominator)
        }
    }
    func testRepeatedSignsInLogArgumentAreLocated() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["ln", "(−)", "(−)", "(−)", "1", "="] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .invalidDomain)
            model.locateFirstDiagnostic()
            XCTAssertEqual(model.snapshot.cursor.path.last?.slot, .argument)
        }
    }
    func testCombinationParameterAfterRepeatedSignsIsLocated() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["5", "nCr", "(−)", "(−)", "6", "="] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .invalidDomain)
            XCTAssertEqual(model.calculationResult, "超出实数定义域")
            model.locateFirstDiagnostic()
            XCTAssertEqual(model.snapshot.cursor.position, 4)
        }
    }
    func testZeroDivisorAfterRepeatedSignsIsLocated() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "/", "(−)", "(−)", "0", "%", "="] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .zeroDenominator)
            XCTAssertEqual(model.calculationResult, "分母不能为零")
            model.locateFirstDiagnostic()
            XCTAssertEqual(model.snapshot.cursor.position, 4)
        }
    }
    func testZeroPercentModuloDivisorIsBlockedAndLocated() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["7", "mod", "0", "%", "="] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .zeroDivisor)
            XCTAssertEqual(model.calculationResult, "除数不能为零")
            model.locateFirstDiagnostic()
            XCTAssertEqual(model.snapshot.cursor.position, 2)
        }
    }
    func testZeroPercentDivisorIsBlockedAndLocated() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "/", "0", "%", "="] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .zeroDenominator)
            XCTAssertEqual(model.calculationResult, "分母不能为零")
            model.locateFirstDiagnostic()
            XCTAssertEqual(model.snapshot.cursor.position, 2)
        }
    }
    func testNegativeBaseBoundFractionExponentIsLocated() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let variables = CalculationVariableStore(fileURL: root.appendingPathComponent("variables.json"))
        try variables.set("A", value: "-8")
        try variables.set("B", value: "1/2")
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, variableStore: variables)
            for key in ["A", "xⁿ", "B", "="] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .invalidDomain)
            XCTAssertEqual(model.calculationResult, "超出实数定义域")
            model.locateFirstDiagnostic()
            XCTAssertEqual(model.snapshot.cursor.path.last?.slot, .exponent)
        }
    }
    func testZeroNegativePowerIsBlockedAndLocated() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["0", "xⁿ", "(−)", "1", "="] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .zeroDenominator)
            XCTAssertEqual(model.calculationResult, "分母不能为零")
            model.locateFirstDiagnostic()
            XCTAssertEqual(model.snapshot.cursor.path.last?.slot, .exponent)
        }
    }
    func testIncompleteDecimalCanBeLocatedAndCompleted() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            model.sendKey(".")
            XCTAssertEqual(model.diagnostics.first?.kind, .missingOperand)
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "请补齐算式")
            model.locateFirstDiagnostic()
            XCTAssertEqual(model.snapshot.cursor.position, 1)
            model.sendKey("5")
            XCTAssertTrue(model.diagnostics.isEmpty)
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "1/2")
        }
    }
    func testNewDiagnosticCancelsOldAsyncResult() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousFactorial: { _ in
                try? await Task.sleep(for: .milliseconds(40)); return "stale"
            }, calculationScheduler: CalculationScheduler(loadingDelay: .milliseconds(5), timeout: .seconds(1)))
        }
        await MainActor.run { for key in ["2", "1", "n!", "=", "/", "0"] { model.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(100))
        await MainActor.run {
            XCTAssertEqual(model.diagnostics.first?.kind, .zeroDenominator)
            XCTAssertNil(model.calculationResult)
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "分母不能为零")
        }
    }

    func testZeroModuloDivisorCanBeLocated() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["7", "mod", "0", "="] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .zeroDivisor)
            XCTAssertEqual(model.calculationResult, "除数不能为零")
            model.locateFirstDiagnostic()
            XCTAssertEqual(model.snapshot.cursor.position, 2)
        }
    }

    func testExcessiveDepthBlocksCalculation() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for _ in 0..<64 { model.sendKey("(") }
            model.sendKey("1")
            XCTAssertEqual(model.diagnostics.first?.kind, .tooComplex)
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "算式过于复杂")
            model.locateFirstDiagnostic()
            XCTAssertEqual(model.snapshot.cursor.path.count, 64)
            model.toggleAngleUnit()
            XCTAssertEqual(model.diagnostics.first?.kind, .tooComplex)
            model.sendKey("AC")
            XCTAssertTrue(model.diagnostics.isEmpty)
        }
    }

    func testOversizedFormulaBlocksUnsafeEditsButAllowsUndoAndClear() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for _ in 0..<64 { model.sendKey("(") }
            XCTAssertEqual(model.diagnostics.first?.kind, .tooComplex)
            XCTAssertTrue(model.isFormulaTooComplex)
            let original = model.snapshot
            for key in ["1", "⌫", "→", "▭/▭", "ANS"] {
                model.sendKey(key)
                XCTAssertEqual(model.snapshot, original)
                XCTAssertEqual(model.answerError, "算式过于复杂，请先撤销或清空")
            }
            XCTAssertTrue(model.sendHardwareKey(.left, modifiers: .shift))
            XCTAssertNil(model.editor.selection)
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "算式过于复杂")
            model.sendKey("↶")
            XCTAssertFalse(model.diagnostics.contains { $0.kind == .tooComplex })
            XCTAssertFalse(model.isFormulaTooComplex)
            XCTAssertNil(model.answerError)
            model.sendKey("1")
            XCTAssertFalse(model.snapshot.expression.isEmpty)
            model.sendKey("AC")
            XCTAssertTrue(model.snapshot.expression.isEmpty)
        }
    }

    func testClearingOversizedRestoredFormulaPreservesSavedHistory() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("history.json")
        let store = CalculationHistoryStore(fileURL: url)
        var node: FormulaNode = .number("1")
        for _ in 0..<64 { node = .paren([node], close: .real) }
        let entry = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [node], cursor: Cursor()), formulaText: "deep", result: "1", angleUnit: "DEG", displayPrecision: 10)
        try store.append(entry)
        let saved = try Data(contentsOf: url)
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, historyStore: store)
            model.restoreHistory(entry)
            XCTAssertEqual(model.diagnostics.first?.kind, .tooComplex)
            model.sendKey("1")
            XCTAssertEqual(model.answerError, "算式过于复杂，请先撤销或清空")
            model.sendKey("AC")
            XCTAssertTrue(model.snapshot.expression.isEmpty)
        }
        XCTAssertEqual(try Data(contentsOf: url), saved)
    }

    func testDeepHistoryIsCheckedBeforeRestoringVariablesOrMode() async {
        var node: FormulaNode = .variable("A")
        for _ in 0..<256 { node = .paren([node], close: .real) }
        let entry = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [node], cursor: Cursor()), formulaText: "deep", result: "1", angleUnit: "RAD", displayPrecision: 10, variableBindings: ["A": "1"])
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            model.restoreHistory(entry)
            XCTAssertEqual(model.diagnostics.first?.kind, .tooComplex)
            XCTAssertFalse(model.isUsingHistoricalVariables)
            XCTAssertEqual(model.angleUnit, .rad)
            model.toggleAngleUnit()
            XCTAssertEqual(model.diagnostics.first?.kind, .tooComplex)
            model.sendKey("AC")
            XCTAssertTrue(model.diagnostics.isEmpty)
        }
    }

    func testRadianTangentPiPoleRechecksAngleMode() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            model.toggleAngleUnit()
            for key in ["tan", "π", "/", "2", "="] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .invalidDomain)
            XCTAssertEqual(model.calculationResult, "超出实数定义域")
            model.locateFirstDiagnostic()
            XCTAssertEqual(model.snapshot.cursor.path.last?.slot, .argument)
            model.toggleAngleUnit()
            XCTAssertTrue(model.diagnostics.isEmpty)
        }
    }

    func testBoundFractionZeroDivisorIsLocated() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let variables = CalculationVariableStore(fileURL: root.appendingPathComponent("variables.json"))
        try variables.set("A", value: "0/3")
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false, variableStore: variables)
            for key in ["7", "/", "A", "="] { model.sendKey(key) }
            XCTAssertEqual(model.calculationResult, "分母不能为零")
            model.locateFirstDiagnostic()
            XCTAssertEqual(model.snapshot.cursor.position, 2)
        }
    }

    func testBoundVariableTangentRechecksAngleMode() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let variables = CalculationVariableStore(fileURL: root.appendingPathComponent("variables.json"))
        try variables.set("A", value: "90")
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousTrigonometric: { _, _, _, _ in "-1.995200412208242" }, variableStore: variables)
        }
        await MainActor.run {
            for key in ["tan", "A", "="] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .invalidDomain)
            XCTAssertEqual(model.calculationResult, "超出实数定义域")
            model.locateFirstDiagnostic()
            XCTAssertEqual(model.snapshot.cursor.path.last?.slot, .argument)
            model.toggleAngleUnit()
            XCTAssertTrue(model.diagnostics.isEmpty)
        }
    }

    func testInvalidCombinationCanBeLocated() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["2", "nCr", "3", "="] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .invalidDomain)
            XCTAssertEqual(model.calculationResult, "超出实数定义域")
            model.locateFirstDiagnostic()
            XCTAssertEqual(model.snapshot.cursor.position, 2)
        }
    }

    func testNegativeRootDiagnosticCanBeLocated() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["√", "(−)", "2", "="] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .invalidDomain)
            XCTAssertEqual(model.calculationResult, "超出实数定义域")
            model.locateFirstDiagnostic()
            XCTAssertEqual(model.snapshot.cursor.path.last?.slot, .radicand)
        }
    }

    func testMissingCellCanBeLocatedAndBlocksCalculation() async {
        await MainActor.run {
            let model = CalculatorScreenModel(enableAnimation: false)
            for key in ["1", "▭/▭"] { model.sendKey(key) }
            XCTAssertEqual(model.diagnostics.first?.kind, .missingOperand)
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "请补齐算式")
            model.locateFirstDiagnostic()
            XCTAssertEqual(model.snapshot.cursor.path.last?.slot, .denominator)
            model.sendKey("2")
            XCTAssertTrue(model.diagnostics.isEmpty)
            model.sendKey("=")
            XCTAssertEqual(model.calculationResult, "1/2")
        }
    }
}
