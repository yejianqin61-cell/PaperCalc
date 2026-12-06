import Foundation
import XCTest
@testable import MathEditorCore

final class CalculusReferenceTests: XCTestCase {
    private struct Reference: Decodable {
        struct Case: Decodable {
            let kind: String
            let a: Int
            let b: Int
            let c: Int?
            let lower: Int
            let upper: Int
            let expected: String
        }
        let schema: String
        let cases: [Case]
    }

    private func number(_ value: Int) -> [FormulaNode] {
        value < 0 ? [.operatorSymbol("-"), .number(String(-value))] : [.number(String(value))]
    }

    func testExactCalculusAgainstIndependentFractionReferences() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/calculus-reference.json"))
        let reference = try JSONDecoder().decode(Reference.self, from: data)
        XCTAssertEqual(reference.schema, "papercalc.calculus-reference/1")
        XCTAssertEqual(reference.cases.count, 200)
        var elapsed: [Double] = []
        var passed = 0
        for (index, item) in reference.cases.enumerated() {
            let x = FormulaNode.variable("x"), k = FormulaNode.variable("k")
            let formula: FormulaNode
            switch item.kind {
            case "integral":
                let body = number(item.a) + [.power([x], [.number("2")]), .operatorSymbol("+")] + number(item.b) + [x, .operatorSymbol("+")] + number(try XCTUnwrap(item.c))
                formula = .integral(lower: number(item.lower), upper: number(item.upper), body: body, variable: "x")
            case "sum_linear":
                let body = number(item.a) + [k, .operatorSymbol("+")] + number(item.b)
                formula = .sum(lower: [.variable("k"), .operatorSymbol("=")] + number(item.lower), upper: number(item.upper), body: body)
            case "sum_reciprocal":
                formula = .sum(lower: [.variable("k"), .operatorSymbol("=")] + number(item.lower), upper: number(item.upper), body: [.fraction([.number("1")], [k])])
            default: XCTFail("Unknown case \(item.kind)"); continue
            }
            let snapshot = EditorSnapshot(expression: [formula], cursor: Cursor())
            let start = ProcessInfo.processInfo.systemUptime
            do {
                let actual = try item.kind == "integral" ? PolynomialIntegral.evaluate(snapshot) : FiniteSum.evaluate(snapshot)
                elapsed.append((ProcessInfo.processInfo.systemUptime - start) * 1000)
                if actual == item.expected { passed += 1 }
                XCTAssertEqual(actual, item.expected, "case \(index): \(item.kind)")
            } catch {
                XCTFail("case \(index): \(item.kind): \(error)")
            }
        }
        let sorted = elapsed.sorted()
        if !sorted.isEmpty {
            let p95 = sorted[Int((Double(sorted.count) * 0.95).rounded(.up)) - 1]
            print("CALCULUS_REFERENCE passed=\(passed)/\(reference.cases.count) p95_ms=\(p95)")
        }
    }
}
