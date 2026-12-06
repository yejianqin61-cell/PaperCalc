import XCTest
@testable import MathEditorCore

final class CubicEquationRequestTests: XCTestCase {
    func testRationalRootsAndBackendVerification() throws {
        let x = FormulaNode.variable("x")
        func factor(_ value: String) -> FormulaNode { .paren([x, .operatorSymbol("-"), .number(value)], close: .real) }
        let snapshot = EditorSnapshot(expression: [factor("1"), factor("2"), factor("3"), .operatorSymbol("="), .number("0")], cursor: Cursor())
        let request = try CubicEquationRequest.compile(snapshot)
        XCTAssertEqual(request.roots, ["1", "2", "3"])
        XCTAssertEqual(try request.verifiedResult(roots: ["3", "2/2", "2"]), "x = 1, 2, 3")
        XCTAssertThrowsError(try request.verifiedResult(roots: ["1", "2"]))
        XCTAssertThrowsError(try request.verifiedResult(roots: ["1", "1", "3"]))
        XCTAssertThrowsError(try request.verifiedResult(roots: ["1", "2", "sqrt(9)"]))
        let half = FormulaNode.paren([.number("2"), x, .operatorSymbol("-"), .number("1")], close: .real)
        let negative = FormulaNode.paren([x, .operatorSymbol("+"), .number("1")], close: .real)
        let rational = EditorSnapshot(expression: [negative, half, factor("2"), .operatorSymbol("="), .number("0")], cursor: Cursor())
        let rationalRequest = try CubicEquationRequest.compile(rational)
        XCTAssertEqual(rationalRequest.roots, ["-1", "1/2", "2"])
        XCTAssertEqual(try rationalRequest.verifiedResult(roots: ["2", "-1", "1/2"]), "x = -1, 1/2, 2")
    }

    func testRepeatedAndSingleRealRoot() throws {
        let x = FormulaNode.variable("x")
        let cube = FormulaNode.power([x], [.number("3")])
        let single = EditorSnapshot(expression: [cube, .operatorSymbol("+"), x, .operatorSymbol("="), .number("0")], cursor: Cursor())
        XCTAssertEqual(try CubicEquationRequest.compile(single).roots, ["0"])
        let repeated = EditorSnapshot(expression: [.power([.paren([x, .operatorSymbol("-"), .number("1")], close: .real)], [.number("3")]), .operatorSymbol("="), .number("0")], cursor: Cursor())
        XCTAssertEqual(try CubicEquationRequest.compile(repeated).roots, ["1"])
        let irrational = EditorSnapshot(expression: [cube, .operatorSymbol("-"), .number("2"), x, .operatorSymbol("="), .number("0")], cursor: Cursor())
        XCTAssertThrowsError(try CubicEquationRequest.compile(irrational))
        let incomplete = EditorSnapshot(expression: [.paren([cube], close: .ghost), .operatorSymbol("="), .number("0")], cursor: Cursor())
        XCTAssertThrowsError(try CubicEquationRequest.compile(incomplete))
    }
}
