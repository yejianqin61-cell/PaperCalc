import Foundation
import XCTest
@testable import MathEditorCore

final class FractionLinearReferenceTests: XCTestCase {
    private struct Reference: Decodable {
        struct Case: Decodable { let a, b, n, d, c, q: Int; let expected: String }
        let schema: String
        let cases: [Case]
    }

    func testConstantDenominatorsAgainstIndependentReferences() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let reference = try JSONDecoder().decode(Reference.self, from: Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/fraction-linear-equation-reference.json")))
        XCTAssertEqual(reference.schema, "papercalc.fraction-linear-reference/1")
        XCTAssertEqual(reference.cases.count, 240)
        func term(_ coefficient: Int, _ constant: Int) -> [FormulaNode] {
            (coefficient < 0 ? [.operatorSymbol("-")] : []) + [.number(String(abs(coefficient))), .variable("x"), .operatorSymbol(constant < 0 ? "-" : "+"), .number(String(abs(constant)))]
        }
        var counts: [String: Int] = [:]
        for (index, item) in reference.cases.enumerated() {
            let nodes: [FormulaNode] = [.fraction(term(item.a, item.b), [.number(String(item.n))]), .operatorSymbol("="), .fraction(term(item.d, item.c), [.number(String(item.q))])]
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
