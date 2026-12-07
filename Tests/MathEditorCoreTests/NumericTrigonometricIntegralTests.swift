import XCTest
@testable import MathEditorCore

final class NumericTrigonometricIntegralTests: XCTestCase {
    func testDividedVariableArguments() throws {
        let x = FormulaNode.variable("x")
        let cases: [([FormulaNode], String, String, String, Bool, Double)] = [
            ([x, .operatorSymbol("/"), .number("2")], "sin", "0", "2", false, 0.9193953882637206),
            ([.fraction([x], [.number("2")])], "sin", "0", "2", false, 0.9193953882637206),
            ([.fraction([.number("2"), .operatorSymbol("*"), x], [.number("4")]), .operatorSymbol("+"), .number("1"), .operatorSymbol("/"), .number("2")], "sin", "0", "2", false, 1.6136907204453395),
            ([x, .operatorSymbol("/"), .number("2"), .operatorSymbol("+"), .number("1"), .operatorSymbol("/"), .number("2")], "sin", "0", "2", false, 1.6136907204453395),
            ([.operatorSymbol("-"), .number("2"), x, .operatorSymbol("/"), .number("4")], "cos", "0", "2", false, 1.682941969615793),
            ([x, .operatorSymbol("/"), .number("2")], "sin", "0", "180", true, 114.59155902616465)
        ]
        for (argument, name, lower, upper, degrees, expected) in cases {
            let input = EditorSnapshot(expression: [.integral(lower: [.number(lower)], upper: [.number(upper)], body: [.function(name, argument, close: .real)], variable: "x")], cursor: Cursor())
            XCTAssertTrue(NumericTrigonometricIntegral.supports(input))
            XCTAssertEqual(try XCTUnwrap(Double(NumericTrigonometricIntegral.evaluate(input, degrees: degrees))), expected, accuracy: 1e-9)
        }
        for argument: [FormulaNode] in [[x, .operatorSymbol("/"), .number("0")], [x, .operatorSymbol("/")], [x, .operatorSymbol("/"), .number("17")], [x, .operatorSymbol("/"), x], [.fraction([x], [x])], [.fraction([x], [.number("0")])], [.fraction([x, .operatorSymbol("+"), .number("1")], [.number("2")])]] {
            let input = EditorSnapshot(expression: [.integral(lower: [.number("0")], upper: [.number("2")], body: [.function("sin", argument, close: .real)], variable: "x")], cursor: Cursor())
            XCTAssertFalse(NumericTrigonometricIntegral.supports(input))
        }
    }
    func testFractionalConstantAndPhase() throws {
        let half = FormulaNode.fraction([.number("1")], [.number("2")])
        let cases: [([FormulaNode], Double)] = [
            ([half], 0.958851077208406),
            ([.number("1"), .operatorSymbol("/"), .number("2")], 0.958851077208406),
            ([.operatorSymbol("-"), half], -0.958851077208406),
            ([.variable("x"), .operatorSymbol("+"), half], 1.6787261774373063),
            ([.variable("x"), .operatorSymbol("+"), .number("1"), .operatorSymbol("/"), .number("2")], 1.6787261774373063),
            ([.variable("x"), .operatorSymbol("-"), half], 0.80684536022267)
        ]
        for (argument, expected) in cases {
            let input = EditorSnapshot(expression: [.integral(lower: [.number("0")], upper: [.number("2")], body: [.function("sin", argument, close: .real)], variable: "x")], cursor: Cursor())
            XCTAssertTrue(NumericTrigonometricIntegral.supports(input))
            XCTAssertEqual(try XCTUnwrap(Double(NumericTrigonometricIntegral.evaluate(input, degrees: false))), expected, accuracy: 1e-12)
        }
        let invalid: [[FormulaNode]] = [
            [.fraction([.number("1")], [.number("0")])],
            [.variable("x"), .operatorSymbol("+"), .fraction([.number("1")], [])],
            [.fraction([.number("20001")], [.number("2")])]
        ]
        for argument in invalid {
            let input = EditorSnapshot(expression: [.integral(lower: [.number("0")], upper: [.number("2")], body: [.function("sin", argument, close: .real)], variable: "x")], cursor: Cursor())
            XCTAssertFalse(NumericTrigonometricIntegral.supports(input))
        }
    }
    func testConstantArgumentsRespectAngleModeAndBounds() throws {
        let cases: [(String, [FormulaNode], String, String, Bool, Double)] = [
            ("sin", [.number("30")], "0", "2", true, 1),
            ("cos", [.number("0")], "2", "5", false, 3),
            ("sin", [.operatorSymbol("-"), .number("30")], "0", "2", true, -1),
            ("sin", [.number("1")], "1", "0", false, -0.8414709848078965),
            ("cos", [.number("90")], "2", "2", true, 0)
        ]
        for (name, argument, lower, upper, degrees, expected) in cases {
            let input = EditorSnapshot(expression: [.integral(lower: [.number(lower)], upper: [.number(upper)], body: [.function(name, argument, close: .real)], variable: "x")], cursor: Cursor())
            XCTAssertTrue(NumericTrigonometricIntegral.supports(input))
            XCTAssertEqual(try XCTUnwrap(Double(NumericTrigonometricIntegral.evaluate(input, degrees: degrees))), expected, accuracy: 1e-12)
        }
        for argument: [FormulaNode] in [[.number("10001")], [.number("1..2")], [.operatorSymbol("-")], [.variable("y")]] {
            let input = EditorSnapshot(expression: [.integral(lower: [.number("0")], upper: [.number("1")], body: [.function("sin", argument, close: .real)], variable: "x")], cursor: Cursor())
            XCTAssertFalse(NumericTrigonometricIntegral.supports(input))
        }
    }
    private func snapshot(_ name: String, _ a: String, _ b: String) -> EditorSnapshot {
        EditorSnapshot(expression: [.integral(lower: [.number(a)], upper: [.number(b)], body: [.function(name, [.variable("x")], close: .real)], variable: "x")], cursor: Cursor())
    }

    func testRadiansDegreesReversalAndOscillation() throws {
        let cases: [(String, String, String, Bool, Double)] = [
            ("sin", "0", "1", false, 0.4596976941318602826),
            ("cos", "0", "1", false, 0.8414709848078965067),
            ("sin", "1", "0", false, -0.4596976941318602826),
            ("sin", "0", "180", true, 114.59155902616464175),
            ("cos", "0", "100", false, -0.50636564110975879),
            ("cos", "2", "2", false, 0)
        ]
        for (name, a, b, degrees, expected) in cases {
            let output = try NumericTrigonometricIntegral.evaluate(snapshot(name, a, b), degrees: degrees)
            XCTAssertEqual(try XCTUnwrap(Double(output)), expected, accuracy: 1e-9, "\(name) \(a)...\(b)")
        }
    }

    func testNarrowIntervalUsesExactRationalWidth() throws {
        let input = snapshot("cos", "9999.999999999", "10000")
        let result = try XCTUnwrap(Double(NumericTrigonometricIntegral.evaluate(input, degrees: false)))
        XCTAssertEqual(result, -0.00000000095215536841182204552582026995452461, accuracy: 1e-20)
    }

    func testIntegerMultipleAngles() throws {
        let x = FormulaNode.variable("x")
        for (name, coefficient, a, b, degrees, expected) in [
            ("sin", 2, "0", "1", false, 0.7080734182735711935),
            ("cos", 16, "0", "100", false, -0.0500765494173059602),
            ("sin", -3, "0", "90", true, -19.0985931710274403),
            ("cos", 0, "1", "3", false, 2.0)
        ] {
            let sign: [FormulaNode] = coefficient < 0 ? [.operatorSymbol("-")] : []
            let argument = sign + [.number(String(abs(coefficient))), x]
            let input = EditorSnapshot(expression: [.integral(lower: [.number(a)], upper: [.number(b)], body: [.function(name, argument, close: .real)], variable: "x")], cursor: Cursor())
            let result = try XCTUnwrap(Double(NumericTrigonometricIntegral.evaluate(input, degrees: degrees)))
            XCTAssertEqual(result, expected, accuracy: 1e-9)
        }
        for argument: [FormulaNode] in [[.number("17"), x], [.number("1.5"), x], [x, .operatorSymbol("+"), .variable("y")]] {
            let input = EditorSnapshot(expression: [.integral(lower: [.number("0")], upper: [.number("1")], body: [.function("sin", argument, close: .real)], variable: "x")], cursor: Cursor())
            XCTAssertFalse(NumericTrigonometricIntegral.supports(input))
        }
    }

    func testConstantPhaseInDegreesAndRadians() throws {
        let x = FormulaNode.variable("x")
        let cases: [([FormulaNode], String, String, String, Bool, Double)] = [
            ([x, .operatorSymbol("+"), .number("1")], "sin", "0", "1", false, 0.9564491424152821044),
            ([.number("2"), x, .operatorSymbol("+"), .number("30")], "sin", "0", "90", true, 49.61960058796128446),
            ([.operatorSymbol("-"), .number("2"), x, .operatorSymbol("+"), .number("1")], "cos", "0", "1", false, 0.8414709848078965067)
        ]
        for (argument, name, a, b, degrees, expected) in cases {
            let input = EditorSnapshot(expression: [.integral(lower: [.number(a)], upper: [.number(b)], body: [.function(name, argument, close: .real)], variable: "x")], cursor: Cursor())
            let result = try XCTUnwrap(Double(NumericTrigonometricIntegral.evaluate(input, degrees: degrees)))
            XCTAssertEqual(result, expected, accuracy: 1e-9)
        }
        for argument: [FormulaNode] in [[x, .operatorSymbol("+"), .number("10001")], [x, .operatorSymbol("+"), .number("1..2")], [x, .operatorSymbol("+"), x]] {
            let input = EditorSnapshot(expression: [.integral(lower: [.number("0")], upper: [.number("1")], body: [.function("sin", argument, close: .real)], variable: "x")], cursor: Cursor())
            XCTAssertFalse(NumericTrigonometricIntegral.supports(input))
        }
    }

    func testRejectsUnsupportedFunctionsAndLargeBounds() {
        XCTAssertFalse(NumericTrigonometricIntegral.supports(snapshot("tan", "0", "1")))
        XCTAssertThrowsError(try NumericTrigonometricIntegral.evaluate(snapshot("tan", "0", "1"), degrees: false))
        XCTAssertThrowsError(try NumericTrigonometricIntegral.evaluate(snapshot("sin", "0", "1001"), degrees: false))
        XCTAssertThrowsError(try NumericTrigonometricIntegral.evaluate(snapshot("sin", "10001", "10001"), degrees: false))
        let closeBounds = EditorSnapshot(expression: [.integral(lower: [.number("1")], upper: [.fraction([.number("10000000000000001")], [.number("10000000000000000")])], body: [.function("sin", [.variable("x")], close: .real)], variable: "x")], cursor: Cursor())
        XCTAssertThrowsError(try NumericTrigonometricIntegral.evaluate(closeBounds, degrees: false))
        let narrowBounds = EditorSnapshot(expression: [.integral(lower: [.fraction([.number("9999999999999999")], [.number("1000000000000")])], upper: [.number("10000")], body: [.function("cos", [.variable("x")], close: .real)], variable: "x")], cursor: Cursor())
        XCTAssertThrowsError(try NumericTrigonometricIntegral.evaluate(narrowBounds, degrees: false))
    }
}
