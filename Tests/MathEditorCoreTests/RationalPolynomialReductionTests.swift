import XCTest
@testable import MathEditorCore

final class RationalPolynomialReductionTests: XCTestCase {
    private let x = FormulaNode.variable("x")
    private func power(_ n: String) -> FormulaNode { .power([x], [.number(n)]) }
    private func fraction(_ numerator: [FormulaNode], _ denominator: [FormulaNode]) -> EditorSnapshot {
        EditorSnapshot(expression: [.fraction(numerator, denominator)], cursor: Cursor())
    }
    func testBankCasesAndOriginalDomain() throws {
        let numerator: [FormulaNode] = [power("2"), .operatorSymbol("-"), .number("4")]
        let denominator: [FormulaNode] = [power("2"), .operatorSymbol("-"), .number("4"), x, .operatorSymbol("+"), .number("4")]
        let first = try RationalPolynomialReduction.reduce(fraction(numerator, denominator))
        XCTAssertEqual(first.expression, "(x + 2)/(x - 2)")
        XCTAssertEqual(first.originalDenominator, "x^2 - (4)×x + 4")
        XCTAssertEqual(first.display, "(x + 2)/(x - 2)；(x^2 - (4)×x + 4) ≠ 0")
        let second = try RationalPolynomialReduction.reduce(fraction([power("2"), .operatorSymbol("-"), .number("1")], [power("2"), .operatorSymbol("+"), .number("2"), x, .operatorSymbol("+"), .number("1")]))
        XCTAssertEqual(second.expression, "(x - 1)/(x + 1)")
        let third = try RationalPolynomialReduction.reduce(fraction([power("4"), .operatorSymbol("-"), .number("1")], [power("2"), .operatorSymbol("-"), .number("1")]))
        XCTAssertEqual(third.expression, "x^2 + 1")
        XCTAssertEqual(third.originalDenominator, "x^2 - 1")
    }
    func testCommonPolynomialAndScalarFactors() throws {
        let numerator: [FormulaNode] = [.number("4"), power("2"), .operatorSymbol("-"), .number("4")]
        let positive: [FormulaNode] = [.number("2"), power("2"), .operatorSymbol("-"), .number("2")]
        let negative: [FormulaNode] = [.operatorSymbol("-"), .number("2"), power("2"), .operatorSymbol("+"), .number("2")]
        XCTAssertEqual(try RationalPolynomialReduction.reduce(fraction(numerator, positive)).expression, "2")
        XCTAssertEqual(try RationalPolynomialReduction.reduce(fraction(numerator, negative)).expression, "-2")
    }
    func testCancellationStopsReduction() async {
        let snapshot = fraction([power("4"), .operatorSymbol("-"), .number("1")], [power("2"), .operatorSymbol("-"), .number("1")])
        let task = Task { withUnsafeCurrentTask { $0?.cancel() }; return try RationalPolynomialReduction.reduce(snapshot) }
        do { _ = try await task.value; XCTFail("expected cancellation") }
        catch is CancellationError { }
        catch { XCTFail("unexpected error: \(error)") }
    }
    func testNoCommonFactorAndZeroNumerator() throws {
        let denominator: [FormulaNode] = [power("2"), .operatorSymbol("-"), .number("1")]
        XCTAssertThrowsError(try RationalPolynomialReduction.reduce(fraction([power("2")], denominator)))
        let zero = try RationalPolynomialReduction.reduce(fraction([.number("0")], denominator))
        XCTAssertEqual(zero.display, "0；(x^2 - 1) ≠ 0")
        XCTAssertThrowsError(try RationalPolynomialReduction.reduce(fraction([.number("0")], [.number("0")])))
        let undefined = FormulaNode.fraction([.number("1")], [.number("0")])
        XCTAssertThrowsError(try RationalPolynomialReduction.reduce(fraction([.number("0"), .operatorSymbol("*"), undefined], denominator)))
    }
}
