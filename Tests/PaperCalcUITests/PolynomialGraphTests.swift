import XCTest
import MathEditorCore
import PaperCalcUI

final class PolynomialGraphTests: XCTestCase {
    func testCompilesEditorPolynomialAndEvaluatesPoints() throws {
        let nodes: [FormulaNode] = [.fraction([.number("1")], [.number("2")]), .power([.variable("x")], [.number("2")]), .operatorSymbol("-"), .number("1")]
        let graph = try PolynomialGraph(snapshot: EditorSnapshot(expression: nodes, cursor: Cursor()))
        XCTAssertEqual(graph.exactCoefficients, ["-1", "0", "1/2"])
        XCTAssertEqual(try XCTUnwrap(graph.value(at: -2)), 1, accuracy: 1e-12)
        XCTAssertEqual(try XCTUnwrap(graph.value(at: 0)), -1, accuracy: 1e-12)
        XCTAssertEqual(try XCTUnwrap(graph.value(at: 3)), 3.5, accuracy: 1e-12)
        XCTAssertNil(graph.value(at: .infinity))
        XCTAssertNil(graph.value(at: .greatestFiniteMagnitude))
    }
    func testGraphModelUsesEditorPolynomialAndCanReturnToDemo() throws {
        let nodes: [FormulaNode] = [.power([.variable("x")], [.number("2")]), .operatorSymbol("-"), .number("1")]
        let polynomial = try PolynomialGraph(snapshot: EditorSnapshot(expression: nodes, cursor: Cursor()))
        var model = GraphDemoModel(selectedFunction: .reciprocal, editorPolynomial: polynomial, showingEditorPolynomial: true)
        XCTAssertEqual(model.evaluate(at: 0), -1)
        XCTAssertEqual(model.continuousPlotDomains, [-2.0...2.0])
        XCTAssertTrue(model.diagnosticSummary.contains("editor-polynomial"))
        model.showingEditorPolynomial = false
        XCTAssertTrue(model.evaluate(at: 0).isNaN)
        XCTAssertEqual(model.continuousPlotDomains.count, 2)
    }
    func testRejectsNonPolynomialAndIncompleteInput() {
        for nodes: [FormulaNode] in [
            [.fraction([.number("1")], [.variable("x")])],
            [.variable("x"), .operatorSymbol("+")],
            [.variable("y")],
            [.power([.variable("x")], [.number("17")])]
        ] {
            XCTAssertThrowsError(try PolynomialGraph(snapshot: EditorSnapshot(expression: nodes, cursor: Cursor())))
        }
    }
}
