import XCTest
@testable import MathEditorCore

final class NumericExponentialIntegralTests: XCTestCase {
    private func integral(_ exponent: [FormulaNode], _ lower: [FormulaNode], _ upper: [FormulaNode]) -> EditorSnapshot {
        EditorSnapshot(expression: [.integral(lower: lower, upper: upper, body: [.power([.variable("e")], exponent)], variable: "x")], cursor: Cursor())
    }
    func testLinearExponentReferencesAndReversedBounds() throws {
        let x = FormulaNode.variable("x")
        let cases: [([FormulaNode], String, String, Double)] = [
            ([x], "0", "1", 1.7182818284590452),
            ([.operatorSymbol("-"), x], "0", "1", 0.6321205588285577),
            ([.number("2"), x, .operatorSymbol("+"), .number("1")], "0", "1", 8.683627547364311),
            ([.number("1")], "0", "2", 5.436563656918091),
            ([x], "1", "0", -1.7182818284590452),
            ([.number("16"), x], "0", "1", 555381.8450317420),
            ([.fraction([.number("1")], [.number("2")]), x], "0", "1", 1.2974425414002563),
            ([x], "2", "2", 0)
        ]
        for (exponent, lower, upper, expected) in cases {
            let input = integral(exponent, [.number(lower)], [.number(upper)])
            XCTAssertTrue(NumericExponentialIntegral.supports(input))
            let actual = try XCTUnwrap(Double(NumericExponentialIntegral.evaluate(input)))
            XCTAssertEqual(actual, expected, accuracy: 1e-12 * max(1, abs(expected)))
        }
    }
    func testSmallWidthAndLargeExponentSpan() throws {
        let x: [FormulaNode] = [.variable("x")]
        let tiny = integral(x, [.number("0")], [.fraction([.number("1")], [.number("1000000000")])])
        XCTAssertEqual(try XCTUnwrap(Double(NumericExponentialIntegral.evaluate(tiny))), 1.0000000005e-9, accuracy: 1e-22)
        let wide = integral(x, [.operatorSymbol("-"), .number("500")], [.number("500")])
        let result = try XCTUnwrap(Double(NumericExponentialIntegral.evaluate(wide)))
        XCTAssertEqual(result / 1.4035922178528375e217, 1, accuracy: 1e-12)
    }
    func testRejectsUnsupportedAndUnsafeInputs() {
        let x = FormulaNode.variable("x")
        let zero: [FormulaNode] = [.number("0")], one: [FormulaNode] = [.number("1")]
        let square = integral([.power([x], [.number("2")])], zero, one)
        XCTAssertFalse(NumericExponentialIntegral.supports(square))
        let invalid = integral([.fraction([.number("1")], [.number("0")])], zero, one)
        XCTAssertFalse(NumericExponentialIntegral.supports(invalid))
        XCTAssertThrowsError(try NumericExponentialIntegral.evaluate(integral([x], zero, [.number("701")])))
        XCTAssertThrowsError(try NumericExponentialIntegral.evaluate(integral([x], zero, [.number("1001")])))
        let close = integral([x], [.number("1")], [.fraction([.number("10000000000000001")], [.number("10000000000000000")])])
        XCTAssertThrowsError(try NumericExponentialIntegral.evaluate(close))
    }
    func testCancelledRequestStops() async {
        let input = integral([.variable("x")], [.number("0")], [.number("1")])
        let task = Task { withUnsafeCurrentTask { $0?.cancel() }; return try NumericExponentialIntegral.evaluate(input) }
        do { _ = try await task.value; XCTFail("cancelled request returned a value") }
        catch is CancellationError { }
        catch { XCTFail("unexpected error: \(error)") }
    }
}
