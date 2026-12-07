import Foundation
import XCTest
@testable import MathEditorCore

final class LinearEquationReferenceTests: XCTestCase {
    private struct Reference: Decodable {
        struct Case: Decodable { let a, b, d, c: Int; let expected: String }
        let schema: String
        let cases: [Case]
    }

    private func term(_ coefficient: Int, _ constant: Int) -> [FormulaNode] {
        let sign: [FormulaNode] = coefficient < 0 ? [.operatorSymbol("-")] : []
        return sign + [.number(String(abs(coefficient))), .variable("x"), .operatorSymbol(constant < 0 ? "-" : "+"), .number(String(abs(constant)))]
    }

    func testAgainstIndependentRationalReferences() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/linear-equation-reference.json"))
        let reference = try JSONDecoder().decode(Reference.self, from: data)
        XCTAssertEqual(reference.schema, "papercalc.linear-equation-reference/1")
        XCTAssertEqual(reference.cases.count, 200)
        var counts: [String: Int] = [:]
        for (index, item) in reference.cases.enumerated() {
            let nodes = term(item.a, item.b) + [.operatorSymbol("=")] + term(item.d, item.c)
            let snapshot = EditorSnapshot(expression: nodes, cursor: Cursor())
            if item.expected == "all" || item.expected == "none" {
                let result = try DegenerateLinearEquation.classify(snapshot)
                XCTAssertEqual(result.result, item.expected == "all" ? "无穷多解" : "无解", "case \(index)")
                XCTAssertThrowsError(try LinearEquationRequest.compile(snapshot))
                counts[item.expected, default: 0] += 1
            } else {
                let request = try LinearEquationRequest.compile(snapshot)
                XCTAssertEqual(request.root, item.expected, "case \(index)")
                XCTAssertEqual(try request.verifiedResult(roots: [item.expected]), "x = \(item.expected)")
                XCTAssertThrowsError(try DegenerateLinearEquation.classify(snapshot))
                counts["unique", default: 0] += 1
            }
        }
        XCTAssertGreaterThan(counts["unique", default: 0], 0)
        XCTAssertGreaterThan(counts["all", default: 0], 0)
        XCTAssertGreaterThan(counts["none", default: 0], 0)
        print("LINEAR_REFERENCE \(counts)")
    }
}
