import Foundation
import XCTest
@testable import MathEditorCore

final class ScaledLinearReferenceTests: XCTestCase {
    private struct Reference: Decodable {
        struct Case: Decodable { let m, a, b, d, c: Int; let expected: String }
        let schema: String
        let cases: [Case]
    }

    func testScaledParenthesesAgainstIndependentReferences() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let reference = try JSONDecoder().decode(Reference.self, from: Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/scaled-linear-equation-reference.json")))
        XCTAssertEqual(reference.schema, "papercalc.scaled-linear-reference/1")
        XCTAssertEqual(reference.cases.count, 240)
        func signed(_ value: Int) -> [FormulaNode] {
            (value < 0 ? [.operatorSymbol("-")] : []) + [.number(String(abs(value)))]
        }
        func term(_ coefficient: Int, _ constant: Int) -> [FormulaNode] {
            signed(coefficient) + [.variable("x"), .operatorSymbol(constant < 0 ? "-" : "+"), .number(String(abs(constant)))]
        }
        var counts: [String: Int] = [:]
        for (index, item) in reference.cases.enumerated() {
            let nodes = signed(item.m) + [.paren(term(item.a, item.b), close: .real), .operatorSymbol("=")] + term(item.d, item.c)
            let snapshot = EditorSnapshot(expression: nodes, cursor: Cursor())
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
        XCTAssertEqual(counts, ["unique": 180, "all": 30, "none": 30])
    }
}
