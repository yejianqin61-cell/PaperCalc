import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class ResultPanelStateTests: XCTestCase {
    func testCalculatingShowsProgress() {
        XCTAssertEqual(state(calculating: true), .calculating)
    }

    func testResultIsShown() {
        XCTAssertEqual(state(result: "579"), .result("579"))
    }

    func testResultSurvivesBlocking() {
        XCTAssertEqual(state(result: "579", blocked: true), .result("579"))
    }

    func testBlockedWithoutResultIsHidden() {
        XCTAssertEqual(state(blocked: true), .hidden)
    }

    func testBlockedWhileCalculatingIsHidden() {
        XCTAssertEqual(state(calculating: true, blocked: true), .hidden)
    }

    func testPreviewIsShownWhenThereIsNoResult() {
        XCTAssertEqual(state(preview: "-9"), .preview("-9"))
    }

    func testEmptyFormulaIsHidden() {
        XCTAssertEqual(state(formula: []), .hidden)
    }

    func testFormulaWithoutAValueShowsAReadableHint() {
        XCTAssertEqual(state(), .hint("3/(x+1)"))
    }

    func testResultWinsOverPreview() {
        XCTAssertEqual(state(result: "579", preview: "-9"), .result("579"))
    }

    func testBlockedResultStaysEvenWhileCalculating() {
        XCTAssertEqual(state(result: "579", calculating: true, blocked: true), .result("579"))
    }

    func testResultTextIsPassedThroughUntouched() {
        for text in ["无实数解", "x = -sqrt(2), sqrt(2)", "≈1.5e+30", "  7  ", "1+", String(repeating: "9", count: 500)] {
            XCTAssertEqual(state(result: text), .result(text))
        }
    }

    func testPreviewTextIsPassedThroughUntouched() {
        for text in ["≈0.5", "√2", "-3π/4", String(repeating: "9", count: 500)] {
            XCTAssertEqual(state(preview: text), .preview(text))
        }
    }

    func testPreviewDoesNotDependOnTheFormula() {
        XCTAssertEqual(state(preview: "-9", formula: []), .preview("-9"))
    }

    func testBlockedEmptyFormulaIsHidden() {
        XCTAssertEqual(state(blocked: true, formula: []), .hidden)
    }

    func testHintShowsMissingPartsAsBoxes() {
        XCTAssertEqual(state(formula: [.fraction([.number("3")], [])]), .hint("3/□"))
        XCTAssertEqual(state(formula: [.number("123"), .operatorSymbol("+"), .number("456")]), .hint("123+456"))
    }

    func testHintNeverShowsTypesettingSource() {
        let formulas: [[FormulaNode]] = [
            fraction,
            [.radical(index: nil, radicand: [.number("2")])],
            [.power([.variable("x")], [])],
            [.integral(lower: [], upper: [], body: [], variable: "x")],
            [.sum(lower: [], upper: [], body: [])],
            [.derivative(variable: "x", body: [])]
        ]
        for formula in formulas {
            guard case let .hint(text) = state(formula: formula) else {
                XCTFail("expected a hint for \(formula)")
                continue
            }
            XCTAssertEqual(text, FormulaReadableText.text(for: formula))
            XCTAssertFalse(text.contains("\\"), text)
            XCTAssertFalse(text.contains("sqrt"), text)
        }
    }

    func testBlockedPreviewNeverTurnsIntoAnythingElse() {
        let value = state(preview: "-9", blocked: true)
        XCTAssertTrue(value == .hidden || value == .preview("-9"), "\(value)")
    }

    func testCalculatingWithAnOldValueShowsProgressOrThatValue() {
        let withResult = state(result: "579", calculating: true)
        XCTAssertTrue(withResult == .calculating || withResult == .result("579"), "\(withResult)")
        let withPreview = state(preview: "-9", calculating: true)
        XCTAssertTrue(withPreview == .calculating || withPreview == .preview("-9"), "\(withPreview)")
    }

    func testEveryInputCombinationStaysWithinTheRules() {
        for result in [nil, "579"] as [String?] {
            for preview in [nil, "-9"] as [String?] {
                for calculating in [false, true] {
                    for blocked in [false, true] {
                        for formula in [[], fraction] {
                            let value = state(result: result, preview: preview, calculating: calculating,
                                              blocked: blocked, formula: formula)
                            let label = "result \(result ?? "nil"), preview \(preview ?? "nil"), calculating \(calculating), "
                                + "blocked \(blocked), empty \(formula.isEmpty), got \(value)"
                            switch value {
                            case .calculating:
                                XCTAssertTrue(calculating && !blocked, label)
                            case let .result(text):
                                XCTAssertEqual(text, result, label)
                            case let .preview(text):
                                XCTAssertNil(result, label)
                                XCTAssertEqual(text, preview, label)
                            case .hint:
                                XCTAssertTrue(result == nil && preview == nil, label)
                                XCTAssertTrue(!calculating && !blocked && !formula.isEmpty, label)
                            case .hidden:
                                XCTAssertNil(result, label)
                            }
                        }
                    }
                }
            }
        }
    }

    private var fraction: [FormulaNode] {
        [.fraction([.number("3")], [.variable("x"), .operatorSymbol("+"), .number("1")])]
    }

    private func state(result: String? = nil, preview: String? = nil, calculating: Bool = false,
                       blocked: Bool = false, formula: [FormulaNode]? = nil) -> ResultPanelState {
        ResultPanelState.make(result: result, preview: preview, isCalculating: calculating,
                              isBlocked: blocked, formula: formula ?? fraction)
    }
}
