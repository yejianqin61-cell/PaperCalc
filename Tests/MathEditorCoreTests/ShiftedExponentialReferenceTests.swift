import Foundation
import XCTest
@testable import MathEditorCore

final class ShiftedExponentialReferenceTests: XCTestCase {
    private struct Reference: Decodable {
        struct Case: Decodable {
            let scaleNumerator, scaleDenominator, offsetNumerator, offsetDenominator, order: Int
            let expected: String
        }
        let schema: String
        let cases: [Case]
    }

    func testIndependentShiftedReferences() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/shifted-exponential-reference.json"))
        let reference = try JSONDecoder().decode(Reference.self, from: data)
        XCTAssertEqual(reference.schema, "papercalc.shifted-exponential-reference/1")
        XCTAssertEqual(reference.cases.count, 80)
        for item in reference.cases {
            let sign: [FormulaNode] = item.scaleNumerator < 0 ? [.operatorSymbol("-")] : []
            let numerator: [FormulaNode] = [.number(String(abs(item.scaleNumerator))), .variable("x")]
            let scale = sign + (item.scaleDenominator == 1 ? numerator : [.fraction(numerator, [.number(String(item.scaleDenominator))])])
            let offset = FormulaNode.fraction([.number(String(abs(item.offsetNumerator)))], [.number(String(item.offsetDenominator))])
            let argument = scale + [.operatorSymbol(item.offsetNumerator < 0 ? "-" : "+"), offset]
            let snapshot = EditorSnapshot(expression: [.power([.variable("e")], argument)], cursor: Cursor())
            XCTAssertEqual(try MaclaurinSeries.expand(snapshot, order: item.order), item.expected,
                           "scale \(item.scaleNumerator)/\(item.scaleDenominator), offset \(item.offsetNumerator)/\(item.offsetDenominator), order \(item.order)")
        }
    }
}
