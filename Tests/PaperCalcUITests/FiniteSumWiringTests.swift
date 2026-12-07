import XCTest
import Foundation
import MathEditorCore
@testable import PaperCalcUI

final class FiniteSumWiringTests: XCTestCase {
    func testPiSumDecimalTimeoutKeepsExactResult() async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { _ in
                try? await Task.sleep(for: .seconds(6))
                return "18.84955592153875943077586029967701730518"
            })
        }
        await MainActor.run { for key in ["Σ", "k", "=", "1", "→", "3", "→", "k", "π", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "6π" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "6π")
            XCTAssertFalse(model.canToggleCalculationFormat)
        }
    }
    func testPiSumPreviewThenSubmitStartsDecimalWithoutPrematureHistory() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let history = CalculationHistoryStore(fileURL: folder.appendingPathComponent("history.json"))
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { _ in
                "18.84955592153875943077586029967701730518"
            }, historyStore: history)
        }
        await MainActor.run { for key in ["Σ", "k", "=", "1", "→", "3", "→", "k", "π"] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationPreview == "6π" }
        await MainActor.run {
            XCTAssertEqual(model.calculationPreview, "6π")
            XCTAssertNil(model.calculationResult)
        }
        XCTAssertTrue(try history.load().isEmpty)
        await MainActor.run { model.sendKey("=") }
        await waitForCalculationState { model.calculationResult == "6π" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "6π")
            XCTAssertTrue(model.canToggleCalculationFormat)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "18.84955592")
        }
        XCTAssertEqual(try history.load().map(\.result), ["6π"])
    }
    func testPiSumDecimalIsOptionalAndInvalidatedOnEdit() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let variables = CalculationVariableStore(fileURL: folder.appendingPathComponent("variables.json"))
        let raw = "18.84955592153875943077586029967701730518"
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { program in
                guard program == "#6,p,*" else { throw ExactCalculation.Failure.unsupported }
                try await Task.sleep(for: .milliseconds(30))
                return raw
            }, variableStore: variables)
        }
        await MainActor.run { for key in ["Σ", "k", "=", "1", "→", "3", "→", "k", "π", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "6π" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "6π")
            XCTAssertTrue(model.canToggleCalculationFormat)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "18.84955592")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "6π")
            for key in ["STO→", "A"] { model.sendKey(key) }
            model.sendKey("AC")
            XCTAssertFalse(model.canToggleCalculationFormat)
        }
        XCTAssertEqual(try variables.load()["A"], "≈" + raw)
        let failure = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { _ in throw ExactCalculation.Failure.outOfRange })
        }
        await MainActor.run { for key in ["Σ", "k", "=", "1", "→", "3", "→", "k", "π", "="] { failure.sendKey(key) } }
        await waitForCalculationState { failure.calculationResult == "6π" }
        await MainActor.run {
            XCTAssertEqual(failure.calculationResult, "6π")
            XCTAssertFalse(failure.canToggleCalculationFormat)
        }
        let stale = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { _ in
                try? await Task.sleep(for: .milliseconds(120))
                return "18.84955592153875943077586029967701730518"
            })
        }
        await MainActor.run { for key in ["Σ", "k", "=", "1", "→", "3", "→", "k", "π", "="] { stale.sendKey(key) } }
        try await Task.sleep(for: .milliseconds(30))
        await MainActor.run { stale.sendKey("AC"); stale.sendKey("2") }
        try await Task.sleep(for: .milliseconds(150))
        await MainActor.run {
            XCTAssertNil(stale.calculationResult)
            XCTAssertEqual(stale.calculationPreview, "2")
            XCTAssertFalse(stale.canToggleCalculationFormat)
        }
    }
    func testEditorSumOfPiMultiples() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let history = CalculationHistoryStore(fileURL: folder.appendingPathComponent("history.json"))
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: history) }
        await MainActor.run { for key in ["Σ", "k", "=", "1", "→", "3", "→", "k", "π", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "6π" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "6π") }
        XCTAssertEqual(try history.load().first?.result, "6π")
        let reopened = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousApproximateProgram: { _ in
                "37.69911184307751886155172059935403461037"
            }, historyStore: history)
        }
        let snapshot = await MainActor.run { () -> EditorSnapshot in
            reopened.sendKey("ANS")
            XCTAssertNil(reopened.answerError)
            return reopened.snapshot
        }
        XCTAssertEqual(try ExactCalculation.piMultiple(for: snapshot).piMultipleExact, "6π")
        await MainActor.run { for key in ["*", "2", "="] { reopened.sendKey(key) } }
        await waitForCalculationState { reopened.calculationResult == "12π" }
        await MainActor.run { XCTAssertEqual(reopened.calculationResult, "12π") }
        XCTAssertEqual(try history.load().first?.result, "12π")
    }
    func testEditorSumWithExactRadicalSavesResult() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let history = CalculationHistoryStore(fileURL: folder.appendingPathComponent("history.json"))
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: history) }
        await MainActor.run { for key in ["Σ", "k", "=", "1", "→", "3", "→", "√", "k", "x²", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "6" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "6") }
        XCTAssertEqual(try history.load().first?.result, "6")
    }
    func testEditorFiniteSum() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let history = CalculationHistoryStore(fileURL: folder.appendingPathComponent("history.json"))
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, historyStore: history) }
        await MainActor.run { for key in ["Σ", "k", "=", "1", "→", "3", "→", "k", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "6" }
        await MainActor.run { XCTAssertEqual(model.calculationResult, "6") }
        XCTAssertEqual(try history.load().first?.result, "6")
    }

    func testRationalSumCanToggleDisplay() async throws {
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
        await MainActor.run { for key in ["Σ", "k", "=", "1", "→", "3", "→", "1", "▭/▭", "k", "="] { model.sendKey(key) } }
        await waitForCalculationState { model.calculationResult == "11/6" }
        await MainActor.run {
            XCTAssertEqual(model.calculationResult, "11/6")
            XCTAssertTrue(model.canToggleCalculationFormat)
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "1.833333333")
            model.toggleCalculationFormat()
            XCTAssertEqual(model.calculationResult, "11/6")
        }
    }
}
