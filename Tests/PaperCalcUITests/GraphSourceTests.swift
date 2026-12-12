import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class GraphSourceTests: XCTestCase {
    private func source(_ nodes: [FormulaNode]) -> GraphSource {
        GraphSource(snapshot: EditorSnapshot(expression: nodes, cursor: Cursor()), degrees: true)
    }

    func testSquareCanBePlotted() {
        let result = source([.power([.variable("x")], [.number("2")])])
        guard case .plottable = result else { return XCTFail("\(result)") }
    }

    func testSineCanBePlotted() {
        let result = source([.function("sin", [.variable("x")], close: .real)])
        guard case .plottable = result else { return XCTFail("\(result)") }
    }

    func testSquareRootCannotBePlottedYet() {
        XCTAssertEqual(source([.radical(index: nil, radicand: [.variable("x")])]), .unsupported)
    }

    func testNothingTypedIsNotAnUnsupportedFormula() {
        XCTAssertEqual(source([]), .empty)
        XCTAssertEqual(GraphSource(snapshot: nil, degrees: true), .empty)
    }
}
