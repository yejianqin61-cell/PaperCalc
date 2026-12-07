import Foundation
import XCTest
@testable import MathEditorCore

final class DecimalEquationReferenceTests: XCTestCase {
    private struct Reference: Decodable {
        struct Case: Decodable {
            let a, b, d, c: Int
            let scalarLeft: Bool
            let expected: String
            enum CodingKeys: String, CodingKey { case a, b, d, c, expected; case scalarLeft = "scalar_left" }
        }
        let schema: String
        let cases: [Case]
    }

    private func term(_ coefficient: Int, _ constant: Int) -> [FormulaNode] {
        let sign: [FormulaNode] = coefficient < 0 ? [.operatorSymbol("-")] : []
        let variable: [FormulaNode] = abs(coefficient) == 10 ? [.variable("x")] : [.number("0.\(abs(coefficient))"), .variable("x")]
        return sign + variable + [.operatorSymbol(constant < 0 ? "-" : "+"), .number("0.\(abs(constant))")]
    }

    func testHundredthsAgainstIndependentRationalReferences() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let filenames = ["hundredths-equation-reference.json", "wide-hundredths-equation-reference.json", "four-digit-hundredths-equation-reference.json"]
        let references = try filenames.map { try JSONDecoder().decode(Reference.self, from: Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/" + $0))) }
        for reference in references {
            XCTAssertEqual(reference.schema, "papercalc.hundredths-equation-reference/1")
            XCTAssertEqual(reference.cases.count, 500)
        }
        func number(_ value: Int) -> String {
            let value = abs(value)
            return "\(value / 100)." + String(format: "%02d", value % 100)
        }
        func signedTerm(_ coefficient: Int, _ constant: Int) -> [FormulaNode] {
            let sign: [FormulaNode] = coefficient < 0 ? [.operatorSymbol("-")] : []
            let variable: [FormulaNode] = abs(coefficient) == 100 ? [.variable("x")] : [.number(number(coefficient)), .variable("x")]
            return sign + variable + [.operatorSymbol(constant < 0 ? "-" : "+"), .number(number(constant))]
        }
        var counts: [String: Int] = [:]
        for (index, item) in references.flatMap(\.cases).enumerated() {
            let left: [FormulaNode] = item.scalarLeft ? (item.b < 0 ? [.operatorSymbol("-")] : []) + [.number(number(item.b))] : signedTerm(item.a, item.b)
            let snapshot = EditorSnapshot(expression: left + [.operatorSymbol("=")] + signedTerm(item.d, item.c), cursor: Cursor())
            if item.expected == "all" || item.expected == "none" {
                XCTAssertEqual(try DegenerateLinearEquation.classify(snapshot).result, item.expected == "all" ? "无穷多解" : "无解", "case \(index)")
                XCTAssertThrowsError(try LinearEquationRequest.compile(snapshot))
                counts[item.expected, default: 0] += 1
            } else {
                let request = try LinearEquationRequest.compile(snapshot)
                XCTAssertEqual(request.root, item.expected, "case \(index)")
                XCTAssertEqual(try request.verifiedResult(roots: [item.expected]), "x = \(item.expected)")
                counts["unique", default: 0] += 1
            }
        }
        for category in ["unique", "all", "none"] { XCTAssertGreaterThan(counts[category, default: 0], 0) }
        print("HUNDREDTHS_EQUATION_REFERENCE \(counts)")
    }

    func testTenthsAgainstIndependentRationalReferences() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let reference = try JSONDecoder().decode(Reference.self, from: Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/decimal-equation-reference.json")))
        XCTAssertEqual(reference.schema, "papercalc.decimal-equation-reference/1")
        XCTAssertEqual(reference.cases.count, 250)
        var counts: [String: Int] = [:]
        for (index, item) in reference.cases.enumerated() {
            let left: [FormulaNode] = item.scalarLeft ? (item.b < 0 ? [.operatorSymbol("-")] : []) + [.number("0.\(abs(item.b))")] : term(item.a, item.b)
            let snapshot = EditorSnapshot(expression: left + [.operatorSymbol("=")] + term(item.d, item.c), cursor: Cursor())
            if item.expected == "all" || item.expected == "none" {
                XCTAssertEqual(try DegenerateLinearEquation.classify(snapshot).result, item.expected == "all" ? "无穷多解" : "无解", "case \(index)")
                XCTAssertThrowsError(try LinearEquationRequest.compile(snapshot))
                counts[item.expected, default: 0] += 1
            } else {
                let request = try LinearEquationRequest.compile(snapshot)
                XCTAssertEqual(request.root, item.expected, "case \(index)")
                XCTAssertEqual(try request.verifiedResult(roots: [item.expected]), "x = \(item.expected)")
                counts["unique", default: 0] += 1
            }
        }
        XCTAssertGreaterThan(counts["unique", default: 0], 0)
        XCTAssertGreaterThan(counts["all", default: 0], 0)
        XCTAssertGreaterThan(counts["none", default: 0], 0)
        print("DECIMAL_EQUATION_REFERENCE \(counts)")
    }
}
