import XCTest
@testable import MathEditorCore

final class PolynomialFiniteLimitTests: XCTestCase {
    func testDegreeSineRationalValuesAtRegularPointsAndPoles() throws {
        let x = FormulaNode.variable("x")
        let sine = FormulaNode.function("sin", [x], close: .real)
        let half = EditorSnapshot(expression: [.fraction([sine], [.number("2")])], cursor: Cursor())
        for (point, expected) in [("30", "1/4"), ("90", "1/2"), ("150", "1/4"),
                                  ("-30", "-1/4"), ("270", "-1/2"), ("-270", "1/2")] {
            XCTAssertEqual(try PolynomialFiniteLimit.evaluate(half, approaching: point, degrees: true), expected)
        }
        let pole = EditorSnapshot(expression: [.fraction([sine], [x, .operatorSymbol("-"), .number("90")])], cursor: Cursor())
        XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(pole, approaching: "90", degrees: true)) {
            XCTAssertEqual($0 as? PolynomialFiniteLimit.Failure, .pole)
        }
        let invalid = EditorSnapshot(expression: [.fraction([sine], [.number("0")])], cursor: Cursor())
        XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(invalid, approaching: "90", degrees: true)) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .divisionByZero)
        }
        XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(half, approaching: "60", degrees: true))
        XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(half, approaching: "90", degrees: false))
    }
    func testDegreeSineLimitsAtNonzeroZeros() throws {
        let x = FormulaNode.variable("x")
        func quotient(_ zero: Int) -> EditorSnapshot {
            let denominator: [FormulaNode] = [x, .operatorSymbol(zero < 0 ? "+" : "-"), .number(String(abs(zero)))]
            return EditorSnapshot(expression: [.fraction([.function("sin", [x], close: .real)], denominator)], cursor: Cursor())
        }
        for (zero, expected) in [(180, "-π/180"), (-180, "-π/180"), (360, "π/180"), (-360, "π/180")] {
            XCTAssertEqual(try PolynomialFiniteLimit.evaluate(quotient(zero), approaching: String(zero), degrees: true), expected)
        }
        let phase: [FormulaNode] = [.number("5"), .power([x], [.number("2")])]
        let nonlinear = EditorSnapshot(expression: [.fraction([.function("sin", phase, close: .real)], [x, .operatorSymbol("-"), .number("6")])], cursor: Cursor())
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(nonlinear, approaching: "6", degrees: true), "-π/3")
        XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(quotient(180), approaching: "180", degrees: false))
        XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(quotient(90), approaching: "90", degrees: true))
    }
    func testSinePolynomialRatiosAtZeroPhase() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let sineSquare = FormulaNode.function("sin", [square], close: .real)
        let sameOrder = EditorSnapshot(expression: [.fraction([sineSquare], [square])], cursor: Cursor())
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(sameOrder, approaching: "0", degrees: false), "1")
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(sameOrder, approaching: "0", degrees: true), "π/180")
        let higherOrder = EditorSnapshot(expression: [.fraction([sineSquare], [x])], cursor: Cursor())
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(higherOrder, approaching: "0", degrees: true), "0")
        let pole = EditorSnapshot(expression: [.fraction([.function("sin", [x], close: .real)], [square])], cursor: Cursor())
        XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(pole, approaching: "0")) {
            XCTAssertEqual($0 as? PolynomialFiniteLimit.Failure, .pole)
        }
        let constantDenominator = EditorSnapshot(expression: [.fraction([sineSquare], [.number("2")])], cursor: Cursor())
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(constantDenominator, approaching: "0"), "0")
        let zeroDenominator = EditorSnapshot(expression: [.fraction([sineSquare], [.number("0")])], cursor: Cursor())
        XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(zeroDenominator, approaching: "0"))
    }
    func testSineLinearRatioInRadiansAndDegrees() throws {
        let x = FormulaNode.variable("x")
        let sine = FormulaNode.function("sin", [x], close: .real)
        let snapshot = EditorSnapshot(expression: [.fraction([sine], [x])], cursor: Cursor())
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(snapshot, approaching: "0", degrees: false), "1")
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(snapshot, approaching: "0", degrees: true), "π/180")
        let ghost = EditorSnapshot(expression: [.fraction([.function("sin", [x], close: .ghost)], [x])], cursor: Cursor())
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(ghost, approaching: "0", degrees: false), "1")
        let empty = EditorSnapshot(expression: [.fraction([.function("sin", [], close: .ghost)], [x])], cursor: Cursor())
        XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(empty, approaching: "0", degrees: false))
        let shifted = EditorSnapshot(expression: [.fraction([.function("sin", [.number("2"), x, .operatorSymbol("-"), .number("2")], close: .real)], [.number("3"), x, .operatorSymbol("-"), .number("3")])], cursor: Cursor())
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(shifted, approaching: "1", degrees: false), "2/3")
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(shifted, approaching: "1", degrees: true), "π/270")
        XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(shifted, approaching: "0", degrees: false))
        let cosine = EditorSnapshot(expression: [.fraction([.function("cos", [x], close: .real)], [x])], cursor: Cursor())
        XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(cosine, approaching: "0", degrees: false))
    }
    func testPrecancelledLimitStopsBeforeInputParsing() async {
        let (gate, release) = AsyncStream<Void>.makeStream()
        let snapshot = EditorSnapshot(expression: [.variable("x")], cursor: Cursor())
        let task = Task.detached {
            var iterator = gate.makeAsyncIterator()
            _ = await iterator.next()
            return try PolynomialFiniteLimit.evaluate(snapshot, approaching: String(repeating: " ", count: 1025))
        }
        task.cancel()
        release.finish()
        do { _ = try await task.value; XCTFail("expected cancellation") }
        catch is CancellationError { }
        catch { XCTFail("expected cancellation, got \(error)") }
    }
    func testIndependentCommonRootMultiplicityReferences() throws {
        let x = FormulaNode.variable("x")
        func linear(root: Int) -> [FormulaNode] {
            [x, .operatorSymbol(root < 0 ? "+" : "-"), .number(String(abs(root)))]
        }
        func ratio(_ numerator: Int, _ denominator: Int) -> String {
            var a = abs(numerator), b = abs(denominator)
            while b != 0 { let remainder = a % b; a = b; b = remainder }
            let sign = (numerator < 0) != (denominator < 0) ? "-" : ""
            let top = abs(numerator) / a, bottom = abs(denominator) / a
            return sign + String(top) + (bottom == 1 ? "" : "/\(bottom)")
        }
        var count = 0
        for root in [-1, 0, 2] {
            for b in [-3, 1, 4] where root + b != 0 {
                for c in [-4, 1, 3] where root + c != 0 {
                    for numeratorOrder in 1...3 {
                        for denominatorOrder in 1...3 {
                            let factor = linear(root: root)
                            let numerator: [FormulaNode] = [.power(factor, [.number(String(numeratorOrder))]), .paren(linear(root: -b), close: .real)]
                            let denominator: [FormulaNode] = [.power(factor, [.number(String(denominatorOrder))]), .paren(linear(root: -c), close: .real)]
                            let snapshot = EditorSnapshot(expression: [.fraction(numerator, denominator)], cursor: Cursor())
                            let label = "root=\(root), b=\(b), c=\(c), n=\(numeratorOrder), d=\(denominatorOrder)"
                            if numeratorOrder < denominatorOrder {
                                XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(snapshot, approaching: String(root)), label) {
                                    XCTAssertEqual($0 as? PolynomialFiniteLimit.Failure, .pole, label)
                                }
                            } else {
                                let expected = numeratorOrder == denominatorOrder ? ratio(root + b, root + c) : "0"
                                XCTAssertEqual(try PolynomialFiniteLimit.evaluate(snapshot, approaching: String(root)), expected, label)
                            }
                            count += 1
                        }
                    }
                }
            }
        }
        XCTAssertEqual(count, 198)
    }
    func testCancellationAvoidsDerivativeCoefficientOverflow() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let term: [FormulaNode] = [.number("9223372036854775807"), square]
        let quotient = EditorSnapshot(expression: [.fraction(term, term)], cursor: Cursor())
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(quotient, approaching: "0"), "1")
    }
    func testPolynomialQuotientsAndRemovableSingularities() throws {
        let x = FormulaNode.variable("x")
        let xMinusOne: [FormulaNode] = [x, .operatorSymbol("-"), .number("1")]
        let squared = FormulaNode.power([x], [.number("2")])
        let numerator: [FormulaNode] = [squared, .operatorSymbol("-"), .number("1")]
        let quotient = EditorSnapshot(expression: [.fraction(numerator, xMinusOne)], cursor: Cursor())
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(quotient, approaching: "1"), "2")
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(quotient, approaching: "2"), "3")
        let repeated = EditorSnapshot(expression: [.fraction([.power(xMinusOne, [.number("3")])], [.power(xMinusOne, [.number("2")])])], cursor: Cursor())
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(repeated, approaching: "1"), "0")
        let pole = EditorSnapshot(expression: [.fraction(xMinusOne, [.power(xMinusOne, [.number("2")])])], cursor: Cursor())
        XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(pole, approaching: "1")) {
            XCTAssertEqual($0 as? PolynomialFiniteLimit.Failure, .pole)
        }
        let zeroDenominator = EditorSnapshot(expression: [.fraction([.number("0")], [x, .operatorSymbol("-"), x])], cursor: Cursor())
        XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(zeroDenominator, approaching: "1"))
    }
    func testExactFiniteLimits() throws {
        let x = FormulaNode.variable("x")
        let polynomial = EditorSnapshot(expression: [.power([x, .operatorSymbol("+"), .number("1")], [.number("2")])], cursor: Cursor())
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(polynomial, approaching: "1/2"), "9/4")
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(polynomial, approaching: "-2"), "1")
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(polynomial, approaching: "0.0"), "1")
        let constant = EditorSnapshot(expression: [.number("7")], cursor: Cursor())
        XCTAssertEqual(try PolynomialFiniteLimit.evaluate(constant, approaching: "9223372036854775807"), "7")
    }

    func testRejectsUnsupportedOrInvalidInputs() {
        let x = FormulaNode.variable("x")
        let unsupported = EditorSnapshot(expression: [.fraction([.number("1")], [x])], cursor: Cursor())
        XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(unsupported, approaching: "0"))
        let invalid = EditorSnapshot(expression: [.fraction([x], [.number("0")])], cursor: Cursor())
        XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(invalid, approaching: "0"))
        let valid = EditorSnapshot(expression: [x], cursor: Cursor())
        for point in ["", "1/0", "infinity", "x"] {
            XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(valid, approaching: point), point)
        }
        XCTAssertThrowsError(try PolynomialFiniteLimit.evaluate(valid, approaching: String(repeating: " ", count: 1024) + "1")) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .outOfRange)
        }
    }
}
