import XCTest
@testable import MathEditorCore

final class RationalPolynomialSumTests: XCTestCase {
    private let x = FormulaNode.variable("x")
    private func sum(_ a: [FormulaNode], _ b: [FormulaNode], _ op: String, _ c: [FormulaNode], _ d: [FormulaNode]) -> EditorSnapshot {
        EditorSnapshot(expression: [.fraction(a, b), .operatorSymbol(op), .fraction(c, d)], cursor: Cursor())
    }
    func testBankCasesAndOriginalDomains() throws {
        let one: [FormulaNode] = [.number("1")]
        let plus: [FormulaNode] = [x, .operatorSymbol("+"), .number("1")]
        let minus: [FormulaNode] = [x, .operatorSymbol("-"), .number("1")]
        XCTAssertEqual(try RationalPolynomialSum.combine(sum(one, [x], "+", one, plus)), "((2)×x + 1)/(x^2 + x)；(x^2 + x) ≠ 0")
        XCTAssertEqual(try RationalPolynomialSum.combine(sum(one, minus, "-", one, plus)), "(2)/(x^2 - 1)；(x^2 - 1) ≠ 0")
        XCTAssertEqual(try RationalPolynomialSum.combine(sum([x], plus, "+", one, plus)), "1；(x^2 + (2)×x + 1) ≠ 0")
        XCTAssertEqual(try RationalPolynomialSum.combine(sum(one, minus, "-", one, minus)), "0；(x^2 - (2)×x + 1) ≠ 0")
    }
    func testRejectsUndefinedAndUnsupportedInputs() {
        let one: [FormulaNode] = [.number("1")]
        XCTAssertThrowsError(try RationalPolynomialSum.combine(sum(one, [.number("0")], "+", one, [x])))
        let undefined = FormulaNode.fraction(one, [.number("0")])
        XCTAssertThrowsError(try RationalPolynomialSum.combine(sum([.number("0"), .operatorSymbol("*"), undefined], [x], "+", one, [x])))
        XCTAssertThrowsError(try RationalPolynomialSum.combine(sum(one, [x], "*", one, [x])))
    }
    func testCancellationStopsCombination() async {
        let snapshot = sum([.number("1")], [x], "+", [.number("1")], [x, .operatorSymbol("+"), .number("1")])
        let task = Task { withUnsafeCurrentTask { $0?.cancel() }; return try RationalPolynomialSum.combine(snapshot) }
        do { _ = try await task.value; XCTFail("expected cancellation") }
        catch is CancellationError { }
        catch { XCTFail("unexpected error: \(error)") }
    }
}
