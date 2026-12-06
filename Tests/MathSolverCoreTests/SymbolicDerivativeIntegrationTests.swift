import XCTest
import MathEditorCore
@testable import MathSolverCore

final class SymbolicDerivativeIntegrationTests: XCTestCase {
    func testPolynomialSemanticsThroughRealSymEngine() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let examples: [([FormulaNode], String)] = [
            ([x, .operatorSymbol("/"), .number("2"), .operatorSymbol("+"), .number("0.5"), square], "1/2 + x"),
            ([.operatorSymbol("-"), square], "-2*x"),
            ([.number("2"), .paren([x, .operatorSymbol("+"), .number("1")], close: .real)], "2"),
            ([x, .operatorSymbol("+"), x, .operatorSymbol("*"), x], "1 + 2*x")
        ]
        for (body, expected) in examples {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
            let request = try SymbolicDerivativeRequest.compile(snapshot)
            XCTAssertEqual(try SymEngineDifferentiator.differentiate(request.expression, variable: request.variable), expected)
        }
    }
    func testEditorPolynomialThroughRealSymEngine() throws {
        var editor = MathEditor()
        ["derivative", "x", "sq", "+", "2", "x"].forEach { editor.input($0) }
        let request = try SymbolicDerivativeRequest.compile(editor.snapshot)
        XCTAssertEqual(request.expression, "((x^2)+(2*x))")
        XCTAssertEqual(try SymEngineDifferentiator.differentiate(request.expression, variable: request.variable), "2 + 2*x")
    }
}
