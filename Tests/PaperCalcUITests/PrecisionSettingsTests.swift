import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class PrecisionSettingsTests: XCTestCase {
    func testPrecisionPersistsAndHistoryRestoreDoesNotOverwritePreference() async throws {
        try await MainActor.run {
            let suiteName = "PaperCalc.precision-tests.\(UUID().uuidString)"
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
            defer { defaults.removePersistentDomain(forName: suiteName) }
            let first = CalculatorScreenModel(enableAnimation: false, precisionDefaults: defaults)
            XCTAssertEqual(first.displayPrecision, 10)
            first.setDisplayPrecision(30)
            let reopened = CalculatorScreenModel(enableAnimation: false, precisionDefaults: defaults)
            XCTAssertEqual(reopened.displayPrecision, 30)
            let entry = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number("1")], cursor: Cursor()), formulaText: "1", result: "1", angleUnit: "DEG", displayPrecision: 15)
            reopened.restoreHistory(entry)
            XCTAssertEqual(reopened.displayPrecision, 15)
            XCTAssertEqual(CalculatorScreenModel(enableAnimation: false, precisionDefaults: defaults).displayPrecision, 30)
            reopened.setDisplayPrecision(15)
            XCTAssertEqual(CalculatorScreenModel(enableAnimation: false, precisionDefaults: defaults).displayPrecision, 15)
            reopened.setDisplayPrecision(16)
            XCTAssertEqual(CalculatorScreenModel(enableAnimation: false, precisionDefaults: defaults).displayPrecision, 16)
            reopened.setDisplayPrecision(31)
            XCTAssertEqual(CalculatorScreenModel(enableAnimation: false, precisionDefaults: defaults).displayPrecision, 16)
        }
    }
    func testAnglePreferenceAndHistoryModeAreIndependent() async throws {
        try await MainActor.run {
            let suite = "PaperCalc.angle-tests.\(UUID().uuidString)"
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            defer { defaults.removePersistentDomain(forName: suite) }
            let first = CalculatorScreenModel(enableAnimation: false, precisionDefaults: defaults)
            XCTAssertEqual(first.angleUnit, .deg)
            first.toggleAngleUnit()
            XCTAssertEqual(CalculatorScreenModel(enableAnimation: false, precisionDefaults: defaults).angleUnit, .rad)
            let entry = CalculationHistoryEntry(snapshot: EditorSnapshot(expression: [.number("1")], cursor: Cursor()), formulaText: "1", result: "1", angleUnit: "DEG", displayPrecision: 10)
            first.restoreHistory(entry)
            XCTAssertEqual(first.angleUnit, .deg)
            XCTAssertEqual(CalculatorScreenModel(enableAnimation: false, precisionDefaults: defaults).angleUnit, .rad)
            first.toggleAngleUnit()
            first.toggleAngleUnit()
            XCTAssertEqual(CalculatorScreenModel(enableAnimation: false, precisionDefaults: defaults).angleUnit, .deg)
            defaults.set("invalid", forKey: "PaperCalc.angleUnit")
            XCTAssertEqual(CalculatorScreenModel(enableAnimation: false, precisionDefaults: defaults).angleUnit, .deg)
        }
    }
    func testInvalidStoredPrecisionUsesDefault() async throws {
        try await MainActor.run {
            let suiteName = "PaperCalc.precision-tests.\(UUID().uuidString)"
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
            defer { defaults.removePersistentDomain(forName: suiteName) }
            defaults.set(999, forKey: "PaperCalc.displayPrecision")
            XCTAssertEqual(CalculatorScreenModel(enableAnimation: false, precisionDefaults: defaults).displayPrecision, 10)
        }
    }
}
