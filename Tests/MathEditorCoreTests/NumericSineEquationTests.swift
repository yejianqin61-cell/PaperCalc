import XCTest
@testable import MathEditorCore

final class NumericSineEquationTests: XCTestCase {
    func testCosineEquationInBothAngleModes() throws {
        let cosine = FormulaNode.function("cos", [.variable("x")], close: .real)
        let half = FormulaNode.fraction([.number("1")], [.number("2")])
        let snapshot = EditorSnapshot(expression: [half, .operatorSymbol("="), cosine], cursor: Cursor())
        let radians = try NumericTrigonometricEquation.compile(snapshot, degrees: false)
        XCTAssertEqual(radians.function, .cosine)
        guard case let .root(value, residual) = radians.solve(lower: 0, upper: 2) else { return XCTFail("missing radian root") }
        XCTAssertEqual(value, Double.pi / 3, accuracy: 1e-10)
        XCTAssertLessThanOrEqual(residual, 1e-10)
        let degrees = try NumericTrigonometricEquation.compile(snapshot, degrees: true)
        guard case let .root(value, _) = degrees.solve(lower: 0, upper: 90) else { return XCTFail("missing degree root") }
        XCTAssertEqual(value, 60, accuracy: 1e-9)
        XCTAssertThrowsError(try NumericSineEquation.compile(snapshot, degrees: true))
    }
    func testRadiansAndDegrees() throws {
        let sine = FormulaNode.function("sin", [.variable("x")], close: .real)
        let half = FormulaNode.fraction([.number("1")], [.number("2")])
        let snapshot = EditorSnapshot(expression: [sine, .operatorSymbol("="), half], cursor: Cursor())
        let radians = try NumericSineEquation.compile(snapshot, degrees: false)
        guard case let .root(value, residual) = radians.solve(lower: 0, upper: 1) else { return XCTFail("missing radian root") }
        XCTAssertEqual(value, Double.pi / 6, accuracy: 1e-10)
        XCTAssertLessThanOrEqual(residual, 1e-10)
        let degrees = try NumericSineEquation.compile(snapshot, degrees: true)
        guard case let .root(degreeValue, _) = degrees.solve(lower: 0, upper: 90) else { return XCTFail("missing degree root") }
        XCTAssertEqual(degreeValue, 30, accuracy: 1e-9)
    }
    func testSwappedSidesAndUnbracketed() throws {
        let sine = FormulaNode.function("sin", [.variable("x")], close: .real)
        let request = try NumericSineEquation.compile(EditorSnapshot(expression: [.number("2"), .operatorSymbol("="), sine], cursor: Cursor()), degrees: false)
        XCTAssertEqual(request.constant, "2")
        XCTAssertEqual(request.solve(lower: -1, upper: 1), .notBracketed)
        XCTAssertEqual(request.solve(lower: -1_000_001, upper: 1), .invalidInput)
    }
    func testRejectsUnsupportedAndIncompleteForms() {
        let examples: [[FormulaNode]] = [
            [.function("sin", [.variable("x")], close: .ghost), .operatorSymbol("="), .number("0")],
            [.function("sin", [.number("2"), .variable("x")], close: .real), .operatorSymbol("="), .number("0")],
            [.function("sin", [.variable("x")], close: .real), .operatorSymbol("="), .paren([.number("1")], close: .ghost)],
            [.function("cos", [.variable("x")], close: .real), .operatorSymbol("="), .number("0")]
        ]
        for nodes in examples { XCTAssertThrowsError(try NumericSineEquation.compile(EditorSnapshot(expression: nodes, cursor: Cursor()), degrees: false)) }
    }
}
