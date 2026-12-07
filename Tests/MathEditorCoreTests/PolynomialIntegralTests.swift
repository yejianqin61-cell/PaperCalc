import XCTest
@testable import MathEditorCore

final class PolynomialIntegralTests: XCTestCase {
    private func integral(_ lower: [FormulaNode], _ upper: [FormulaNode], _ body: [FormulaNode]) throws -> String {
        try PolynomialIntegral.evaluate(EditorSnapshot(expression: [.integral(lower: lower, upper: upper, body: body, variable: "x")], cursor: Cursor()))
    }

    func testCancelledTermsInConstantDivisors() throws {
        let x = FormulaNode.variable("x")
        let divisor: [FormulaNode] = [x, .operatorSymbol("-"), x, .operatorSymbol("+"), .number("2")]
        let structured: [FormulaNode] = [.fraction([x], divisor)]
        let explicit: [FormulaNode] = [x, .operatorSymbol("/"), .paren(divisor, close: .real)]
        for body in [structured, explicit] {
            XCTAssertEqual(try integral([.number("0")], [.number("2")], body), "1")
            XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: body, cursor: Cursor())), "(1/4)×x^2 + C")
        }
        let zero: [FormulaNode] = [x, .operatorSymbol("-"), x]
        XCTAssertThrowsError(try integral([.number("0")], [.number("1")], [.fraction([x], zero)])) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .divisionByZero)
        }
        XCTAssertThrowsError(try integral([.number("0")], [.number("1")], [x, .operatorSymbol("/"), .paren(zero, close: .real)])) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .divisionByZero)
        }
        XCTAssertThrowsError(try integral([.number("0")], [.number("1")], [.fraction([x], [x])]))
        let invalid: [FormulaNode] = [x, .operatorSymbol("-"), x, .operatorSymbol("+"), .fraction([.number("1")], [.number("0")])]
        XCTAssertThrowsError(try integral([.number("0")], [.number("1")], [.fraction([x], invalid)]))
    }

    func testEqualLargeBoundsAvoidOverflowButStillValidateIntegrand() throws {
        let large: [FormulaNode] = [.number("9223372036854775807")]
        let square = FormulaNode.power([.variable("x")], [.number("2")])
        XCTAssertEqual(try integral(large, large, [square]), "0")
        XCTAssertEqual(try integral([.fraction([.number("2")], [.number("4")])], [.number("0.5")], [square]), "0")
        XCTAssertThrowsError(try integral(large, large, [.fraction([.number("1")], [.number("0")])]))
        XCTAssertThrowsError(try integral(large, large, [.function("sin", [.variable("x")], close: .real)]))
    }

    func testCancelledHighDegreeTermsAvoidUnneededPowers() throws {
        let x = FormulaNode.variable("x")
        let highPower = FormulaNode.power([x], [.number("16")])
        let body: [FormulaNode] = [highPower, .operatorSymbol("-"), highPower, .operatorSymbol("+"), .number("1")]
        XCTAssertEqual(try integral([.number("3000000000")], [.number("3000000001")], body), "1")
        XCTAssertEqual(try integral([.operatorSymbol("-"), .number("9223372036854775807")], [.number("9223372036854775807")], [x, .operatorSymbol("-"), x]), "0")
        XCTAssertThrowsError(try integral([.number("0")], [.number("1")], [highPower, .operatorSymbol("-"), highPower, .operatorSymbol("+"), .fraction([.number("1")], [.number("0")])]))
    }

    func testLargeBoundsWithSmallCoefficientAvoidIntermediateOverflow() throws {
        let maximum: [FormulaNode] = [.number("9223372036854775807")]
        let minimum: [FormulaNode] = [.operatorSymbol("-"), .number("9223372036854775807")]
        let half: [FormulaNode] = [.fraction([.number("1")], [.number("2")])]
        XCTAssertEqual(try integral(minimum, maximum, half), "9223372036854775807")
        XCTAssertEqual(try integral(maximum, minimum, half), "-9223372036854775807")
        XCTAssertThrowsError(try integral(minimum, maximum, [.number("1")]))
    }

    func testOddPolynomialOnLargeSymmetricBounds() throws {
        let maximum: [FormulaNode] = [.number("9223372036854775807")]
        let minimum: [FormulaNode] = [.operatorSymbol("-"), .number("9223372036854775807")]
        let x = FormulaNode.variable("x")
        let cubic = FormulaNode.power([x], [.number("3")])
        let odd: [FormulaNode] = [cubic, .operatorSymbol("-"), .number("2"), x]
        XCTAssertEqual(try integral(minimum, maximum, odd), "0")
        XCTAssertEqual(try integral(maximum, minimum, odd), "0")
        XCTAssertEqual(try integral([.operatorSymbol("-"), .number("2")], [.number("2")], [x, .operatorSymbol("+"), .number("1")]), "4")
        XCTAssertThrowsError(try integral(minimum, maximum, [x, .operatorSymbol("+"), .fraction([.number("1")], [.number("0")])]))
    }

    func testPolynomialIntegrals() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        XCTAssertEqual(try integral([.number("0")], [.number("1")], [square]), "1/3")
        XCTAssertEqual(try integral([.number("1")], [.number("0")], [square]), "-1/3")
        XCTAssertEqual(try integral([.number("0")], [.number("2")], [.paren([x, .operatorSymbol("+"), .number("1")], close: .real), x]), "14/3")
        XCTAssertEqual(try integral([.operatorSymbol("-"), .number("1")], [.number("1")], [x]), "0")
        XCTAssertEqual(try integral([.number("0")], [.number("1")], [.fraction([x], [.number("2")])]), "1/4")
        XCTAssertEqual(try integral([.number("2")], [.number("2")], [x]), "0")
    }

    func testRejectsNonpolynomialAndInvalidExpressions() {
        let x = FormulaNode.variable("x")
        for body: [FormulaNode] in [[.fraction([.number("1")], [x])], [.function("sin", [x], close: .real)], [.power([x], [.number("17")])], [.variable("y")], []] {
            XCTAssertThrowsError(try integral([.number("0")], [.number("1")], body), "\(body)")
        }
        XCTAssertThrowsError(try integral([.number("0")], [.number("1")], [.fraction([x], [.number("0")])]))
    }
}
