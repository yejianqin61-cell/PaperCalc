import Foundation
import XCTest
@testable import MathEditorCore

final class QuadrantSeriesReferenceTests: XCTestCase {
    private struct Reference: Decodable {
        struct Case: Decodable {
            let kind: String
            let offset, numerator, denominator, order: Int
            let expected: String
        }
        let schema: String
        let cases: [Case]
    }

    func testIndependentQuadrantReferences() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/quadrant-series-reference.json"))
        let reference = try JSONDecoder().decode(Reference.self, from: data)
        XCTAssertEqual(reference.schema, "papercalc.quadrant-series-reference/1")
        XCTAssertEqual(reference.cases.count, 240)
        for item in reference.cases {
            let sign: [FormulaNode] = item.numerator < 0 ? [.operatorSymbol("-")] : []
            let numerator: [FormulaNode] = [.number(String(abs(item.numerator))), .variable("x")]
            let scale = sign + (item.denominator == 1 ? numerator : [.fraction(numerator, [.number(String(item.denominator))])])
            let argument = scale + [.operatorSymbol(item.offset < 0 ? "-" : "+"), .number(String(abs(item.offset)))]
            let snapshot = EditorSnapshot(expression: [.function(item.kind, argument, close: .real)], cursor: Cursor())
            XCTAssertEqual(try MaclaurinSeries.expand(snapshot, order: item.order, degrees: true), item.expected,
                           "\(item.kind), scale \(item.numerator)/\(item.denominator), offset \(item.offset), order \(item.order)")
        }
    }
}
