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
    func testQuadraticFeaturesAndViewportClipping() throws {
        let square = FormulaNode.power([.variable("x")], [.number("2")])
        let snapshot = EditorSnapshot(expression: [square, .operatorSymbol("-"), .number("1")], cursor: Cursor())
        let graph = try PolynomialGraph(snapshot: snapshot)
        let features = graph.features(in: .defaultViewport)
        XCTAssertEqual(Set(features.filter { $0.kind == .root }.map(\.x)), Set([-1, 1]))
        let vertex = try XCTUnwrap(features.first { $0.kind == .minimum })
        XCTAssertEqual(vertex.x, 0, accuracy: 1e-12)
        XCTAssertEqual(vertex.y, -1, accuracy: 1e-12)
        let clipped = GraphViewport(xMin: 0.5, xMax: 2, yMin: -2, yMax: 2)
        XCTAssertEqual(graph.features(in: clipped).map(\.x), [1])
    }
    func testRepeatedNoRealAndLinearRoots() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let repeated = try PolynomialGraph(snapshot: EditorSnapshot(expression: [square, .operatorSymbol("-"), .number("2"), x, .operatorSymbol("+"), .number("1")], cursor: Cursor()))
        XCTAssertEqual(repeated.features(in: .defaultViewport).filter { $0.kind == .root }.map(\.x), [1])
        let noRoots = try PolynomialGraph(snapshot: EditorSnapshot(expression: [square, .operatorSymbol("+"), .number("1")], cursor: Cursor()))
        XCTAssertTrue(noRoots.features(in: .defaultViewport).filter { $0.kind == .root }.isEmpty)
        let line = try PolynomialGraph(snapshot: EditorSnapshot(expression: [.number("2"), x, .operatorSymbol("-"), .number("1")], cursor: Cursor()))
        XCTAssertEqual(line.features(in: .defaultViewport).map(\.x), [0.5])
    }
    func testGraphModelUsesEditorPolynomialAndCanReturnToDemo() throws {
        let nodes: [FormulaNode] = [.power([.variable("x")], [.number("2")]), .operatorSymbol("-"), .number("1")]
        let polynomial = try PolynomialGraph(snapshot: EditorSnapshot(expression: nodes, cursor: Cursor()))
        var model = GraphDemoModel(selectedFunction: .reciprocal, editorPolynomial: polynomial, showingEditorPolynomial: true)
        XCTAssertEqual(model.evaluate(at: 0), -1)
        XCTAssertEqual(model.continuousPlotDomains, [-2.0...2.0])
        XCTAssertTrue(model.diagnosticSummary.contains("editor-polynomial"))
        XCTAssertEqual(model.editorFeatures.filter { $0.kind == .root }.count, 2)
        model.viewport = GraphViewport(xMin: 0.5, xMax: 2, yMin: -2, yMax: 2)
        XCTAssertEqual(model.editorFeatures.filter { $0.kind == .root }.map(\.x), [1])
        model.showingEditorPolynomial = false
        XCTAssertTrue(model.editorFeatures.isEmpty)
        model.viewport = .defaultViewport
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
