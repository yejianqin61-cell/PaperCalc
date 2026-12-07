import Foundation
import XCTest
@testable import MathEditorCore

final class MaclaurinReferenceTests: XCTestCase {
    private struct Reference: Decodable {
        struct Case: Decodable {
            let kind: String
            let degrees: Bool
            let numerator, denominator, order: Int
            let expected: String
        }
        let schema: String
        let cases: [Case]
    }

    func testIndependentRationalReferences() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/maclaurin-reference.json"))
        let reference = try JSONDecoder().decode(Reference.self, from: data)
        XCTAssertEqual(reference.schema, "papercalc.maclaurin-reference/1")
        XCTAssertEqual(reference.cases.count, 245)
        for item in reference.cases {
            let sign: [FormulaNode] = item.numerator < 0 ? [.operatorSymbol("-")] : []
            let numerator: [FormulaNode] = [.number(String(abs(item.numerator))), .variable("x")]
            let argument = sign + (item.denominator == 1 ? numerator : [.fraction(numerator, [.number(String(item.denominator))])])
            let node: FormulaNode = item.kind == "exp" ? .power([.variable("e")], argument) : .function(item.kind, argument, close: .real)
            let snapshot = EditorSnapshot(expression: [node], cursor: Cursor())
            XCTAssertEqual(try MaclaurinSeries.expand(snapshot, order: item.order, degrees: item.degrees), item.expected,
                           "\(item.kind), \(item.numerator)/\(item.denominator), order \(item.order), degrees \(item.degrees)")
        }
    }
}
