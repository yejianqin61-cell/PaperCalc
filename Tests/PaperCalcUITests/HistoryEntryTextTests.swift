import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class HistoryEntryTextTests: XCTestCase {
    private func entry(_ expression: [FormulaNode], formulaText: String) -> CalculationHistoryEntry {
        CalculationHistoryEntry(
            snapshot: EditorSnapshot(expression: expression, cursor: Cursor()),
            formulaText: formulaText,
            result: "1",
            angleUnit: "deg",
            displayPrecision: 10
        )
    }

    func testFractionKeepsItsGrouping() {
        let nodes: [FormulaNode] = [.fraction([.number("3")], [.variable("x"), .operatorSymbol("+"), .number("1")])]
        let history = entry(nodes, formulaText: "3/x+1")
        XCTAssertEqual(HistoryEntryText.formula(for: history), "3/(x+1)")
        XCTAssertEqual(HistoryEntryText.spoken(for: history), "3/(x+1) 等于 1")
    }

    func testOversizedFormulaFallsBackToTheSavedText() {
        var node = FormulaNode.number("1")
        for _ in 0..<100 { node = .paren([node], close: .real) }
        let history = entry([node], formulaText: "深层算式")
        XCTAssertEqual(HistoryEntryText.formula(for: history), "深层算式")
        XCTAssertEqual(HistoryEntryText.spoken(for: history), "深层算式 等于 1")
    }
}
