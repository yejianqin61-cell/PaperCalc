import Foundation
import XCTest
@testable import MathEditorCore

final class NumericExponentialIntegralTests: XCTestCase {
    private struct Reference: Decodable {
        struct Case: Decodable { let coefficient, offset, lower, upper, expected: String }
        let schema: String
        let cases: [Case]
    }
    func testAgainstHighPrecisionReferences() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/exponential-integral-reference.json"))
        let reference = try JSONDecoder().decode(Reference.self, from: data)
        XCTAssertEqual(reference.schema, "papercalc.exponential-integral-reference/1")
        XCTAssertEqual(reference.cases.count, 72)
        func number(_ text: String) -> [FormulaNode] {
            let negative = text.hasPrefix("-")
            let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
            let value: FormulaNode = parts.count == 2 ? .fraction([.number(String(parts[0]))], [.number(String(parts[1]))]) : .number(String(parts[0]))
            return negative ? [.operatorSymbol("-"), value] : [value]
        }
        for (index, item) in reference.cases.enumerated() {
            let offset = number(item.offset)
            let exponent = number(item.coefficient) + [.variable("x"), .operatorSymbol("+"), .paren(offset, close: .real)]
            let input = integral(exponent, number(item.lower), number(item.upper))
            let actual = try XCTUnwrap(Double(NumericExponentialIntegral.evaluate(input)))
            let expected = try XCTUnwrap(Double(item.expected))
            XCTAssertNotEqual(expected, 0, "case \(index) must use an absolute tolerance for a zero reference")
            XCTAssertEqual(actual / expected, 1, accuracy: 1e-12, "case \(index)")
        }
    }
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
    func testTinyIntegralRetainsRelativeAccuracyInBothDirections() throws {
        let exponent: [FormulaNode] = [.variable("x"), .operatorSymbol("-"), .number("100")]
        let lower: [FormulaNode] = [.operatorSymbol("-"), .number("600")]
        let upper: [FormulaNode] = [.operatorSymbol("-"), .number("599")]
        // Decimal with 60 digits: exp(-699) - exp(-700).
        let reference = 1.69417030396262986001273440130213636507511902623666255738230e-304
        let forward = try XCTUnwrap(Double(NumericExponentialIntegral.evaluate(integral(exponent, lower, upper))))
        let backward = try XCTUnwrap(Double(NumericExponentialIntegral.evaluate(integral(exponent, upper, lower))))
        XCTAssertEqual(forward / reference, 1, accuracy: 1e-12)
        XCTAssertEqual(backward / reference, -1, accuracy: 1e-12)
    }
    func testRejectsUnsupportedAndUnsafeInputs() {
        let x = FormulaNode.variable("x")
        let zero: [FormulaNode] = [.number("0")], one: [FormulaNode] = [.number("1")]
        let square = integral([.power([x], [.number("2")])], zero, one)
        XCTAssertTrue(NumericExponentialIntegral.isCandidate(square))
        XCTAssertFalse(NumericExponentialIntegral.supports(square))
        XCTAssertThrowsError(try NumericExponentialIntegral.evaluate(square))
        let invalid = integral([.fraction([.number("1")], [.number("0")])], zero, one)
        XCTAssertFalse(NumericExponentialIntegral.supports(invalid))
        XCTAssertThrowsError(try NumericExponentialIntegral.evaluate(integral([x], zero, [.number("701")])))
        XCTAssertThrowsError(try NumericExponentialIntegral.evaluate(integral([x], zero, [.number("1001")])))
        let close = integral([x], [.number("1")], [.fraction([.number("10000000000000001")], [.number("10000000000000000")])])
        XCTAssertThrowsError(try NumericExponentialIntegral.evaluate(close))
    }
    func testCandidateRoutingDefersComplexityValidation() {
        let x = FormulaNode.variable("x")
        let term = FormulaNode.power([x, .operatorSymbol("+"), .number("1")], [.number("16")])
        let sum = (0..<60).flatMap { $0 == 0 ? [term] : [.operatorSymbol("+"), term] }
        let candidate = integral([.paren(sum, close: .real)], [.number("0")], [.number("1")])
        XCTAssertTrue(NumericExponentialIntegral.isCandidate(candidate))
        XCTAssertThrowsError(try NumericExponentialIntegral.evaluate(candidate))
        let unrelated = EditorSnapshot(expression: [.number("1")], cursor: Cursor())
        XCTAssertFalse(NumericExponentialIntegral.isCandidate(unrelated))
    }
    func testCancelledRequestStops() async {
        let input = integral([.variable("x")], [.number("0")], [.number("1")])
        let task = Task { withUnsafeCurrentTask { $0?.cancel() }; return try NumericExponentialIntegral.evaluate(input) }
        do { _ = try await task.value; XCTFail("cancelled request returned a value") }
        catch is CancellationError { }
        catch { XCTFail("unexpected error: \(error)") }
    }
}
