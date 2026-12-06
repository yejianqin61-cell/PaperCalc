import XCTest
@testable import MathEditorCore

final class LinearEquationRequestTests: XCTestCase {
    func testExactSolutionAndVerification() throws {
        let snapshot = EditorSnapshot(expression: [.number("2"), .variable("x"), .operatorSymbol("+"), .number("3"), .operatorSymbol("="), .number("4")], cursor: Cursor())
        let request = try LinearEquationRequest.compile(snapshot)
        XCTAssertEqual(request.root, "1/2")
        XCTAssertEqual(try request.verifiedResult(roots: ["1/2"]), "x = 1/2")
        XCTAssertEqual(request.steps.count, 3)
        XCTAssertThrowsError(try request.verifiedResult(roots: ["2"]))
        XCTAssertThrowsError(try request.verifiedResult(roots: ["1/2", "2"]))
    }

    func testUnsupportedAndZeroCoefficient() {
        for nodes: [FormulaNode] in [
            [.number("0"), .variable("x"), .operatorSymbol("+"), .number("1"), .operatorSymbol("="), .number("1")],
            [.number("2"), .variable("x"), .operatorSymbol("+"), .variable("x"), .operatorSymbol("="), .number("1")],
            [.number("2"), .variable("x"), .operatorSymbol("+"), .number("1"), .operatorSymbol("="), .variable("x")],
            [.number("2"), .variable("x"), .operatorSymbol("+"), .number("1"), .operatorSymbol("=")]
        ] { XCTAssertThrowsError(try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))) }
    }
}
