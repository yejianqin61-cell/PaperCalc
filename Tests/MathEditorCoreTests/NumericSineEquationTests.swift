import XCTest
@testable import MathEditorCore

final class NumericSineEquationTests: XCTestCase {
    func testAnalyticDegreeRootsAcrossSlopesOffsetsAndPeriods() throws {
        var count = 0
        for (name, angle) in [("sin", 30), ("cos", 60)] {
            for slope in -5...5 where slope != 0 {
                for offset in -3...3 {
                    for period in -1...1 {
                        let argument: [FormulaNode] = (slope < 0 ? [.operatorSymbol("-")] : []) +
                            [.number(String(abs(slope))), .variable("x"), .operatorSymbol(offset < 0 ? "-" : "+"), .number(String(abs(offset)))]
                        let half = FormulaNode.fraction([.number("1")], [.number("2")])
                        let snapshot = EditorSnapshot(expression: [.function(name, argument, close: .real), .operatorSymbol("="), half], cursor: Cursor())
                        let request = try NumericTrigonometricEquation.compile(snapshot, degrees: true)
                        let expected = Double(angle + 360 * period - offset) / Double(slope)
                        let result = request.solve(lower: expected - 0.125, upper: expected + 0.125)
                        guard case let .root(value, residual) = result else {
                            XCTFail("\(name), slope=\(slope), offset=\(offset), period=\(period): \(result)")
                            continue
                        }
                        XCTAssertEqual(value, expected, accuracy: 1e-9)
                        XCTAssertLessThanOrEqual(residual, 1e-10)
                        count += 1
                    }
                }
            }
        }
        XCTAssertEqual(count, 420)
    }
    func testInteriorBracketWhenEndpointsHaveSameSign() throws {
        let sine = FormulaNode.function("sin", [.variable("x")], close: .real)
        let half = FormulaNode.fraction([.number("1")], [.number("2")])
        let snapshot = EditorSnapshot(expression: [sine, .operatorSymbol("="), half], cursor: Cursor())
        let request = try NumericTrigonometricEquation.compile(snapshot, degrees: true)
        guard case let .root(value, residual) = request.solve(lower: 0, upper: 180) else { return XCTFail("missing interior root") }
        XCTAssertEqual(value, 30, accuracy: 1e-9)
        XCTAssertLessThanOrEqual(residual, 1e-10)
    }
    func testLargeCancellationDoesNotCreateFalseRoot() throws {
        let argument: [FormulaNode] = [.variable("x"), .operatorSymbol("-"), .number("1")]
        let rhs: [FormulaNode] = [.number("9007199254740993"), .variable("x"), .operatorSymbol("-"), .number("9007199254740992")]
        let snapshot = EditorSnapshot(expression: [.function("sin", argument, close: .real), .operatorSymbol("=")] + rhs, cursor: Cursor())
        let request = try NumericTrigonometricEquation.compile(snapshot, degrees: false)
        XCTAssertEqual(request.solve(lower: 1, upper: 1.00000000001), .notConverged)
        XCTAssertNil(request.residual(at: 1))
    }
    func testExactConstantOutsideRangeCannotRoundIntoAFalseRoot() throws {
        let numerator = FormulaNode.number("10000000000000001")
        let denominator = FormulaNode.number("10000000000000000")
        for (name, lower, upper) in [("sin", Double.pi / 2, 2.0), ("cos", 0.0, 1.0)] {
            let function = FormulaNode.function(name, [.variable("x")], close: .real)
            let fraction = FormulaNode.fraction([numerator], [denominator])
            for sign in [false, true] {
                let rhs: [FormulaNode] = (sign ? [.operatorSymbol("-")] : []) + [fraction]
                let snapshot = EditorSnapshot(expression: [function, .operatorSymbol("=")] + rhs, cursor: Cursor())
                let request = try NumericTrigonometricEquation.compile(snapshot, degrees: false)
                let interval = sign ? (-upper, -lower) : (lower, upper)
                XCTAssertEqual(request.solve(lower: interval.0, upper: interval.1), .noRealRoots)
                XCTAssertNil(request.residual(at: interval.0))
                XCTAssertEqual(request.solve(lower: interval.1, upper: interval.0), .invalidInput)
            }
        }
        let cosine = FormulaNode.function("cos", [.variable("x")], close: .real)
        let exact = try NumericTrigonometricEquation.compile(EditorSnapshot(expression: [cosine, .operatorSymbol("="), .number("1")], cursor: Cursor()), degrees: false)
        XCTAssertEqual(exact.solve(lower: 0, upper: 1), .root(value: 0, residual: 0))
    }
    func testTrigonometricEqualsLinearExpression() throws {
        let cosine = FormulaNode.function("cos", [.variable("x")], close: .real)
        let snapshot = EditorSnapshot(expression: [cosine, .operatorSymbol("="), .variable("x")], cursor: Cursor())
        let request = try NumericTrigonometricEquation.compile(snapshot, degrees: false)
        XCTAssertEqual(request.targetDescription, "(1)x + (0)")
        guard case let .root(value, residual) = request.solve(lower: 0, upper: 1) else { return XCTFail("missing root") }
        XCTAssertEqual(value, 0.7390851332151607, accuracy: 1e-10)
        XCTAssertLessThanOrEqual(residual, 1e-10)
        let swapped = EditorSnapshot(expression: [.variable("x"), .operatorSymbol("="), cosine], cursor: Cursor())
        let swappedRequest = try NumericTrigonometricEquation.compile(swapped, degrees: false)
        guard case let .root(other, _) = swappedRequest.solve(lower: 0, upper: 1) else { return XCTFail("missing swapped root") }
        XCTAssertEqual(other, value)
        let nonlinear = EditorSnapshot(expression: [cosine, .operatorSymbol("="), .power([.variable("x")], [.number("2")])], cursor: Cursor())
        XCTAssertThrowsError(try NumericTrigonometricEquation.compile(nonlinear, degrees: false))
    }
    func testLinearArgumentsAndBounds() throws {
        let argument: [FormulaNode] = [.number("2"), .variable("x"), .operatorSymbol("+"), .number("1")]
        let sine = FormulaNode.function("sin", argument, close: .real)
        let snapshot = EditorSnapshot(expression: [sine, .operatorSymbol("="), .number("0")], cursor: Cursor())
        let request = try NumericTrigonometricEquation.compile(snapshot, degrees: false)
        XCTAssertEqual(request.slope, "2")
        XCTAssertEqual(request.offset, "1")
        XCTAssertEqual(request.argumentDescription, "(2)x + (1)")
        guard case let .root(value, _) = request.solve(lower: -1, upper: 0) else { return XCTFail("missing root") }
        XCTAssertEqual(value, -0.5, accuracy: 1e-10)
        XCTAssertEqual(request.solve(lower: 500_000, upper: 600_000), .invalidInput)
        XCTAssertThrowsError(try NumericSineEquation.compile(snapshot, degrees: false))
        let quadratic = FormulaNode.function("sin", [.power([.variable("x")], [.number("2")])], close: .real)
        XCTAssertThrowsError(try NumericTrigonometricEquation.compile(EditorSnapshot(expression: [quadratic, .operatorSymbol("="), .number("0")], cursor: Cursor()), degrees: false))
    }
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
        XCTAssertEqual(request.solve(lower: -1, upper: 1), .noRealRoots)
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
