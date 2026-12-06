import Foundation
import XCTest
@testable import MathEditorCore

final class QuadraticReferenceTests: XCTestCase {
    private struct Reference: Decodable {
        struct Case: Decodable { let a, b, c: Int; let roots: [String] }
        let schema: String
        let cases: [Case]
    }

    func testRationalQuadraticsAgainstIndependentReferences() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let reference = try JSONDecoder().decode(Reference.self, from: Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/quadratic-rational-reference.json")))
        XCTAssertEqual(reference.schema, "papercalc.quadratic-rational-reference/1")
        XCTAssertEqual(reference.cases.count, 300)
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        var counts: [Int: Int] = [:]
        for (index, item) in reference.cases.enumerated() {
            let sign: [FormulaNode] = item.a < 0 ? [.operatorSymbol("-")] : []
            let nodes: [FormulaNode] = sign + [.number(String(abs(item.a))), square, .operatorSymbol(item.b < 0 ? "-" : "+"), .number(String(abs(item.b))), x, .operatorSymbol(item.c < 0 ? "-" : "+"), .number(String(abs(item.c))), .operatorSymbol("="), .number("0")]
            let request = try QuadraticEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertEqual(request.roots, item.roots, "case \(index)")
            XCTAssertNoThrow(try request.verifiedResult(roots: item.roots.reversed()), "case \(index)")
            counts[item.roots.count, default: 0] += 1
        }
        XCTAssertEqual(counts, [2: 200, 1: 50, 0: 50])
    }
}
