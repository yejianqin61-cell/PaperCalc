import Foundation
import XCTest
@testable import MathEditorCore

final class NumericIntegralReferenceTests: XCTestCase {
    private struct Reference: Decodable {
        struct Case: Decodable {
            let name, lower, upper, expected: String
            let degrees: Bool
        }
        let schema: String
        let cases: [Case]
    }

    private func bound(_ text: String) -> [FormulaNode] {
        text.hasPrefix("-") ? [.operatorSymbol("-"), .number(String(text.dropFirst()))] : [.number(text)]
    }

    func testAgainstHighPrecisionAntiderivatives() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/trig-integral-reference.json"))
        let reference = try JSONDecoder().decode(Reference.self, from: data)
        XCTAssertEqual(reference.schema, "papercalc.trig-integral-reference/1")
        XCTAssertEqual(reference.cases.count, 80)
        var timings: [Double] = []
        var passed = 0
        for (index, item) in reference.cases.enumerated() {
            let node = FormulaNode.integral(lower: bound(item.lower), upper: bound(item.upper), body: [.function(item.name, [.variable("x")], close: .real)], variable: "x")
            let snapshot = EditorSnapshot(expression: [node], cursor: Cursor())
            let start = ProcessInfo.processInfo.systemUptime
            do {
                let text = try NumericTrigonometricIntegral.evaluate(snapshot, degrees: item.degrees)
                timings.append((ProcessInfo.processInfo.systemUptime - start) * 1000)
                let actual = try XCTUnwrap(Double(text)), expected = try XCTUnwrap(Double(item.expected))
                let tolerance = 1e-10 * max(1, abs(expected))
                if abs(actual - expected) <= tolerance { passed += 1 }
                XCTAssertEqual(actual, expected, accuracy: tolerance, "case \(index)")
            } catch { XCTFail("case \(index): \(error)") }
        }
        let sorted = timings.sorted()
        if !sorted.isEmpty {
            let p95 = sorted[Int((Double(sorted.count) * 0.95).rounded(.up)) - 1]
            print("TRIG_INTEGRAL_REFERENCE passed=\(passed)/\(reference.cases.count) p95_ms=\(p95)")
        }
    }
}
