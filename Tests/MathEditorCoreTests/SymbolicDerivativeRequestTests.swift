import XCTest
@testable import MathEditorCore

final class SymbolicDerivativeRequestTests: XCTestCase {
    private func request(_ body: [FormulaNode]) throws -> SymbolicDerivativeRequest {
        try SymbolicDerivativeRequest.compile(EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor()))
    }

    func testPolynomialAndExactDecimalCompilation() throws {
        let body: [FormulaNode] = [.number("2"), .variable("x"), .operatorSymbol("+"), .power([.variable("x")], [.number("2")]), .operatorSymbol("-"), .number("0.5")]
        let result = try request(body)
        XCTAssertEqual(result.variable, "x")
        XCTAssertEqual(result.expression, "(((2*x)+(x^2))-(5/10))")
        XCTAssertEqual(try request([.variable("x"), .operatorSymbol("/"), .number("2")]).expression, "(x/2)")
        XCTAssertEqual(try request([.fraction([.variable("x")], [.number("2")])]).expression, "(x/2)")
        XCTAssertEqual(try request([.operatorSymbol("-"), .variable("x"), .operatorSymbol("*"), .number("3")]).expression, "((-x)*3)")
    }

    func testSineCosineRespectAngleModeAndNesting() throws {
        let sine = FormulaNode.function("sin", [.variable("x")], close: .real)
        let cosine = FormulaNode.function("cos", [sine], close: .real)
        let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.number("2"), cosine])], cursor: Cursor())
        XCTAssertEqual(try SymbolicDerivativeRequest.compile(snapshot, degrees: false).expression, "(2*cos(sin(x)))")
        XCTAssertEqual(try SymbolicDerivativeRequest.compile(snapshot, degrees: true).expression, "(2*cos(((sin(((x*pi)/180))*pi)/180)))")
        let empty = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function("sin", [], close: .ghost)])], cursor: Cursor())
        XCTAssertThrowsError(try SymbolicDerivativeRequest.compile(empty))
    }

    func testUnsupportedAndIncompleteInput() {
        let rejected: [[FormulaNode]] = [
            [.variable("y")], [.function("tan", [.variable("x")], close: .real)],
            [.variable("x"), .operatorSymbol("/"), .variable("x")],
            [.fraction([.variable("x")], [.number("0")])],
            [.power([.variable("x")], [.number("17")])],
            [.number("1"), .operatorSymbol("!")]
        ]
        for body in rejected { XCTAssertThrowsError(try request(body), "\(body)") }
        XCTAssertThrowsError(try request([])) { XCTAssertEqual($0 as? SymbolicDerivativeRequest.Failure, .incomplete) }
        XCTAssertThrowsError(try request([.variable("x"), .operatorSymbol("+")])) { XCTAssertEqual($0 as? SymbolicDerivativeRequest.Failure, .incomplete) }
        let otherVariable = EditorSnapshot(expression: [.derivative(variable: "t", body: [.variable("t")])], cursor: Cursor())
        XCTAssertThrowsError(try SymbolicDerivativeRequest.compile(otherVariable))
    }

    func testBoundsAndEditorInput() throws {
        var editor = MathEditor()
        ["derivative", "x", "sq"].forEach { editor.input($0) }
        XCTAssertEqual(try SymbolicDerivativeRequest.compile(editor.snapshot).expression, "(x^2)")
        XCTAssertThrowsError(try request(Array(repeating: .variable("x"), count: 513))) {
            XCTAssertEqual($0 as? SymbolicDerivativeRequest.Failure, .tooComplex)
        }
    }
}
