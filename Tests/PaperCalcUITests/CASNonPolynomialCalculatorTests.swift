import Foundation
import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class CASNonPolynomialCalculatorTests: XCTestCase {
    private struct Bank: Decodable {
        struct Problem: Decodable {
            let id, input: String
            let expected: [String]?
            enum CodingKeys: String, CodingKey { case id, input, expected }
            init(from decoder: Decoder) throws {
                let container = try decoder.container(keyedBy: CodingKeys.self)
                id = try container.decode(String.self, forKey: .id)
                input = try container.decode(String.self, forKey: .input)
                expected = try? container.decode([String].self, forKey: .expected)
            }
        }
        let problems: [Problem]
    }
    func testExactSkippedCasesThroughCalculatorSubmission() async throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let bank = try JSONDecoder().decode(Bank.self, from: Data(contentsOf: root.appendingPathComponent("tests-spec/cas/cas_cases.json")))
        let x = FormulaNode.variable("x")
        func minus(_ value: String) -> [FormulaNode] { [x, .operatorSymbol("-"), .number(value)] }
        var cases: [(id: String, input: String, expected: [String], left: FormulaNode, right: FormulaNode)] = []
        for (id, a, b) in [("047", "1", "2"), ("048", "2", "3"), ("049", "3", "5")] {
            cases.append(("CAS-SOL-" + id, "(x-\(a))/(x-\(b))=0", [a], .fraction(minus(a), minus(b)), .number("0")))
        }
        for (id, offset, target, answer) in [("050", "0", "3", "9"), ("051", "1", "2", "3"), ("052", "2", "4", "14"), ("053", "3", "5", "22")] {
            cases.append(("CAS-SOL-" + id, "sqrt(x+\(offset))=\(target)", [answer], .radical(index: nil, radicand: [x, .operatorSymbol("+"), .number(offset)]), .number(target)))
        }
        for (id, base, target, answer) in [("054", "2", "8", "3"), ("055", "3", "81", "4")] {
            cases.append(("CAS-SOL-" + id, "\(base)^x=\(target)", [answer], .power([.number(base)], [x]), .number(target)))
        }
        cases.append(("CAS-SOL-056", "exp(x)=exp(2)", ["2"], .power([.variable("e")], [x]), .power([.variable("e")], [.number("2")])))
        cases.append(("CAS-SOL-059", "abs(x)=3", ["-3", "3"], .abs([x], close: .real), .number("3")))
        cases.append(("CAS-SOL-060", "abs(x-2)=5", ["-3", "7"], .abs(minus("2"), close: .real), .number("5")))
        XCTAssertEqual(cases.count, 12)
        for item in cases {
            let problem = try XCTUnwrap(bank.problems.first { $0.id == item.id })
            XCTAssertEqual(problem.input, item.input, item.id)
            XCTAssertEqual(problem.expected, item.expected, item.id)
            let snapshot = EditorSnapshot(expression: [item.left, .operatorSymbol("="), item.right], cursor: Cursor())
            let entry = CalculationHistoryEntry(snapshot: snapshot, formulaText: item.input, result: "", angleUnit: "DEG", displayPrecision: 10)
            let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false) }
            await MainActor.run { model.restoreHistory(entry); model.sendKey("=") }
            var result: String?
            for _ in 0..<100 {
                result = await MainActor.run { model.calculationResult }
                if result != nil { break }
                try await Task.sleep(for: .milliseconds(10))
            }
            XCTAssertEqual(result, "x = " + item.expected.joined(separator: ", "), item.id)
        }
    }
}
