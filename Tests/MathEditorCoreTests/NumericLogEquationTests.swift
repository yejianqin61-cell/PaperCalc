import Foundation
import XCTest
@testable import MathEditorCore

final class NumericLogEquationTests: XCTestCase {
    func testCASBankLogarithmsThroughBoundedNumericSolver() throws {
        struct Bank: Decodable {
            struct Problem: Decodable {
                let id, input: String
                let expected: [String]?
                enum CodingKeys: String, CodingKey { case id, input, expected }
                init(from decoder: Decoder) throws {
                    let values = try decoder.container(keyedBy: CodingKeys.self)
                    id = try values.decode(String.self, forKey: .id)
                    input = try values.decode(String.self, forKey: .input)
                    expected = try? values.decode([String].self, forKey: .expected)
                }
            }
            let problems: [Problem]
        }
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let bank = try JSONDecoder().decode(Bank.self, from: Data(contentsOf: root.appendingPathComponent("tests-spec/cas/cas_cases.json")))
        let cases: [(String, String, String, FormulaNode, String, Double, Double, Double)] = [
            ("CAS-SOL-057", "log(x,10)=2", "100", .log(base: [.number("10")], argument: [.variable("x")]), "2", 1, 200, 100),
            ("CAS-SOL-058", "ln(x)=1", "E", .function("ln", [.variable("x")], close: .real), "1", 1, 4, Foundation.exp(1))
        ]
        for (id, input, expectedText, logarithm, rhs, lower, upper, expected) in cases {
            let problem = try XCTUnwrap(bank.problems.first { $0.id == id })
            XCTAssertEqual(problem.input, input)
            XCTAssertEqual(problem.expected, [expectedText])
            let snapshot = EditorSnapshot(expression: [logarithm, .operatorSymbol("="), .number(rhs)], cursor: Cursor())
            let equation = try NumericLogEquation.compile(snapshot)
            guard case let .root(value, residual) = equation.solve(lower: lower, upper: upper) else { return XCTFail("missing root: \(id)") }
            XCTAssertEqual(value, expected, accuracy: 1e-8, id)
            XCTAssertLessThanOrEqual(residual, 1e-10, id)
        }
    }

    func testReciprocalBaseUpperBoundAndSwappedSides() throws {
        let logarithm = FormulaNode.log(base: [.fraction([.number("1")], [.number("1000")])], argument: [.variable("x")])
        for expression: [FormulaNode] in [[logarithm, .operatorSymbol("="), .number("1")], [.number("1"), .operatorSymbol("="), logarithm]] {
            let request = try NumericLogEquation.compile(EditorSnapshot(expression: expression, cursor: Cursor()))
            XCTAssertEqual(request.baseDescription, "log_(1/1000)")
            guard case let .root(value, residual) = request.solve(lower: 0.0005, upper: 0.002) else { return XCTFail("missing root") }
            XCTAssertEqual(value, 0.001, accuracy: 1e-10)
            XCTAssertLessThanOrEqual(residual, 1e-10)
            XCTAssertEqual(request.solve(lower: 0, upper: 0.002), .nonFiniteValue)
        }
    }
    func testReciprocalIntegerBaseLogarithm() throws {
        let logarithm = FormulaNode.log(base: [.fraction([.number("1")], [.number("2")])], argument: [.variable("x")])
        let snapshot = EditorSnapshot(expression: [logarithm, .operatorSymbol("="), .number("3")], cursor: Cursor())
        let request = try NumericLogEquation.compile(snapshot)
        XCTAssertEqual(request.base, .reciprocal)
        XCTAssertEqual(request.integerBase, 2)
        XCTAssertEqual(request.baseDescription, "log_(1/2)")
        guard case let .root(value, residual) = request.solve(lower: 0.05, upper: 1) else { return XCTFail("missing root") }
        XCTAssertEqual(value, 0.125, accuracy: 1e-9)
        XCTAssertLessThanOrEqual(residual, 1e-10)
        XCTAssertEqual(request.solve(lower: -1, upper: 1), .nonFiniteValue)
        for (numerator, denominator) in [("1", "0"), ("1", "1"), ("1", "1001"), ("2", "4")] {
            let node = FormulaNode.log(base: [.fraction([.number(numerator)], [.number(denominator)])], argument: [.variable("x")])
            XCTAssertThrowsError(try NumericLogEquation.compile(EditorSnapshot(expression: [node, .operatorSymbol("="), .number("1")], cursor: Cursor())))
        }
    }
    func testIntegerBaseLogarithm() throws {
        let logarithm = FormulaNode.log(base: [.number("2")], argument: [.variable("x")])
        let snapshot = EditorSnapshot(expression: [logarithm, .operatorSymbol("="), .number("3")], cursor: Cursor())
        let request = try NumericLogEquation.compile(snapshot)
        XCTAssertEqual(request.base, .integer)
        XCTAssertEqual(request.integerBase, 2)
        XCTAssertEqual(request.baseDescription, "log_2")
        guard case let .root(value, residual) = request.solve(lower: 1, upper: 16) else { return XCTFail("missing root") }
        XCTAssertEqual(value, 8, accuracy: 1e-9)
        XCTAssertLessThanOrEqual(residual, 1e-10)
        XCTAssertEqual(request.solve(lower: -1, upper: 16), .nonFiniteValue)
        for base in ["0", "1", "1001"] {
            let node = FormulaNode.log(base: [.number(base)], argument: [.variable("x")])
            XCTAssertThrowsError(try NumericLogEquation.compile(EditorSnapshot(expression: [node, .operatorSymbol("="), .number("1")], cursor: Cursor())))
        }
    }
    func testCommonLogarithmEquation() throws {
        let forms: [FormulaNode] = [
            .function("log", [.variable("x")], close: .real),
            .log(base: [.number("10")], argument: [.variable("x")])
        ]
        for logarithm in forms {
            let snapshot = EditorSnapshot(expression: [logarithm, .operatorSymbol("="), .number("1")], cursor: Cursor())
            let request = try NumericLogEquation.compile(snapshot)
            XCTAssertEqual(request.base, .common)
            guard case let .root(value, residual) = request.solve(lower: 1, upper: 100) else { return XCTFail("missing root") }
            XCTAssertEqual(value, 10, accuracy: 1e-9)
            XCTAssertLessThanOrEqual(residual, 1e-10)
            XCTAssertEqual(request.solve(lower: -1, upper: 100), .nonFiniteValue)
        }
    }
    func testExactFractionBoundaryProof() throws {
        let argument: [FormulaNode] = [.number("3"), .variable("x"), .operatorSymbol("-"), .number("1")]
        let snapshot = EditorSnapshot(expression: [.log(base: nil, argument: argument), .operatorSymbol("="), .number("0")], cursor: Cursor())
        let request = try NumericLogEquation.compile(snapshot)
        XCTAssertTrue(request.isExactDomainBoundary(endpoint: " 1/3 "))
        XCTAssertTrue(request.isExactDomainViolation(endpoint: "3333333333333333/10000000000000000"))
        XCTAssertTrue(request.isExactDomainViolation(endpoint: "1/3"))
        XCTAssertFalse(request.isExactDomainViolation(endpoint: "3333333333333334/10000000000000000"))
        XCTAssertFalse(request.isExactDomainBoundary(endpoint: "0.3333333333333334"))
        XCTAssertFalse(request.isExactDomainBoundary(endpoint: "1/0"))
        XCTAssertFalse(request.isExactDomainBoundary(endpoint: "3.333e-1"))
    }
    func testScientificNotationBoundaryProof() throws {
        let argument: [FormulaNode] = [.number("10"), .variable("x"), .operatorSymbol("-"), .number("1")]
        let snapshot = EditorSnapshot(expression: [.log(base: nil, argument: argument), .operatorSymbol("="), .number("0")], cursor: Cursor())
        let request = try NumericLogEquation.compile(snapshot)
        for value in ["1e-1", " +10E-2 ", ".1e0"] { XCTAssertTrue(request.isExactDomainBoundary(endpoint: value)) }
        XCTAssertTrue(request.isExactDomainViolation(endpoint: "9e-2"))
        XCTAssertFalse(request.isExactDomainViolation(endpoint: "10000000000000001e-17"))
        XCTAssertFalse(request.isExactDomainViolation(endpoint: "1e-1000"))
        XCTAssertFalse(request.isExactDomainViolation(endpoint: "+-1e-1"))
    }
    func testNaturalLogAndSwappedSides() throws {
        let logarithm = FormulaNode.function("ln", [.variable("x")], close: .real)
        for nodes: [FormulaNode] in [[logarithm, .operatorSymbol("="), .number("1")], [.number("1"), .operatorSymbol("="), logarithm]] {
            let request = try NumericLogEquation.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
            guard case let .root(value, residual) = request.solve(lower: 1, upper: 4) else { return XCTFail("missing root") }
            XCTAssertEqual(value, Foundation.exp(1), accuracy: 1e-10)
            XCTAssertLessThanOrEqual(residual, 1e-10)
        }
    }
    func testDomainAndRoundingGuard() throws {
        let logarithm = FormulaNode.function("ln", [.variable("x")], close: .real)
        let request = try NumericLogEquation.compile(EditorSnapshot(expression: [logarithm, .operatorSymbol("="), .number("1")], cursor: Cursor()))
        XCTAssertEqual(request.solve(lower: -1, upper: 4), .nonFiniteValue)
        XCTAssertEqual(request.solve(lower: 0, upper: 4), .nonFiniteValue)
        XCTAssertEqual(request.solve(lower: Double.leastNonzeroMagnitude, upper: 4), .notConverged)
        XCTAssertEqual(request.solve(lower: 1, upper: 1), .invalidInput)
        XCTAssertEqual(request.solve(lower: 1, upper: 2), .notBracketed)
    }
    func testLinearTermsAndUnsupportedInput() throws {
        let argument: [FormulaNode] = [.number("2"), .variable("x"), .operatorSymbol("+"), .number("1")]
        let logarithm = FormulaNode.function("ln", argument, close: .real)
        let request = try NumericLogEquation.compile(EditorSnapshot(expression: [logarithm, .operatorSymbol("="), .number("0")], cursor: Cursor()))
        guard case let .root(value, _) = request.solve(lower: -0.25, upper: 0.5) else { return XCTFail("missing root") }
        XCTAssertEqual(value, 0, accuracy: 1e-10)
        let ghost = FormulaNode.function("ln", [.variable("x")], close: .ghost)
        XCTAssertThrowsError(try NumericLogEquation.compile(EditorSnapshot(expression: [ghost, .operatorSymbol("="), .number("1")], cursor: Cursor())))
        let based = FormulaNode.log(base: [.number("1")], argument: [.variable("x")])
        XCTAssertThrowsError(try NumericLogEquation.compile(EditorSnapshot(expression: [based, .operatorSymbol("="), .number("1")], cursor: Cursor())))
    }
    func testExactNonzeroIntegerBoundary() throws {
        let argument: [FormulaNode] = [.number("2"), .variable("x"), .operatorSymbol("-"), .number("2")]
        let logarithm = FormulaNode.function("ln", argument, close: .real)
        let request = try NumericLogEquation.compile(EditorSnapshot(expression: [logarithm, .operatorSymbol("="), .number("0")], cursor: Cursor()))
        XCTAssertEqual(request.solve(lower: 1, upper: 3), .nonFiniteValue)
    }
    func testDyadicBoundaryAndNearbyPositiveValue() throws {
        let argument: [FormulaNode] = [.number("2"), .variable("x"), .operatorSymbol("-"), .number("1")]
        let logarithm = FormulaNode.function("ln", argument, close: .real)
        let request = try NumericLogEquation.compile(EditorSnapshot(expression: [logarithm, .operatorSymbol("="), .number("0")], cursor: Cursor()))
        XCTAssertEqual(request.solve(lower: 0.5, upper: 2), .nonFiniteValue)
        XCTAssertEqual(request.solve(lower: 0.5.nextUp, upper: 2), .notConverged)
    }
    func testInteriorRootWhenEndpointSignsMatch() throws {
        let logarithm = FormulaNode.function("ln", [.variable("x")], close: .real)
        let rhs = FormulaNode.fraction([.variable("x"), .operatorSymbol("-"), .number("1")], [.number("2")])
        let request = try NumericLogEquation.compile(EditorSnapshot(expression: [logarithm, .operatorSymbol("="), rhs], cursor: Cursor()))
        guard case let .root(value, residual) = request.solve(lower: 0.2, upper: 5) else { return XCTFail("missing interior root") }
        XCTAssertEqual(value, 1, accuracy: 1e-9)
        XCTAssertLessThanOrEqual(residual, 1e-10)
    }
}
