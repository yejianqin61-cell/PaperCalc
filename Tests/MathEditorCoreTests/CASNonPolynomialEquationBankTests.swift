import Foundation
import XCTest
@testable import MathEditorCore

final class CASNonPolynomialEquationBankTests: XCTestCase {
    private struct Bank: Decodable {
        struct Problem: Decodable {
            let id, input: String
            let expected: [String]?
            enum CodingKeys: String, CodingKey { case id, input, expected }
            init(from decoder: Decoder) throws {
                let values = try decoder.container(keyedBy: CodingKeys.self)
                id = try values.decode(String.self, forKey: .id)
                input = try values.decode(String.self, forKey: .input)
                expected = try? values.decode([String].self, forKey: .expected)
            }
        }
        let problems: [Problem]
    }
    private struct BridgeReport: Decodable {
        struct Row: Decodable { let id, outcome: String? }
        let results: [Row]
    }
    private enum Kind { case rational, squareRoot, integerExponential, sameBase, logarithm, absolute }
    private struct Case {
        let id, input: String
        let expected: [String]
        let snapshot: EditorSnapshot
        let kind: Kind
    }
    private func snapshot(_ left: FormulaNode, _ right: FormulaNode) -> EditorSnapshot {
        EditorSnapshot(expression: [left, .operatorSymbol("="), right], cursor: Cursor())
    }
    func testEverySkippedBridgeEquationAgainstBank() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let directory = root.appendingPathComponent("tests-spec/cas")
        let bank = try JSONDecoder().decode(Bank.self, from: Data(contentsOf: directory.appendingPathComponent("cas_cases.json")))
        let report = try JSONDecoder().decode(BridgeReport.self, from: Data(contentsOf: directory.appendingPathComponent("symengine-solve-report.json")))
        let x = FormulaNode.variable("x")
        func minus(_ value: String) -> [FormulaNode] { [x, .operatorSymbol("-"), .number(value)] }
        var cases: [Case] = []
        for (id, a, b) in [("047", "1", "2"), ("048", "2", "3"), ("049", "3", "5")] {
            cases.append(Case(id: "CAS-SOL-" + id, input: "(x-\(a))/(x-\(b))=0", expected: [a], snapshot: snapshot(.fraction(minus(a), minus(b)), .number("0")), kind: .rational))
        }
        for (id, offset, target, answer) in [("050", "0", "3", "9"), ("051", "1", "2", "3"), ("052", "2", "4", "14"), ("053", "3", "5", "22")] {
            cases.append(Case(id: "CAS-SOL-" + id, input: "sqrt(x+\(offset))=\(target)", expected: [answer], snapshot: snapshot(.radical(index: nil, radicand: [x, .operatorSymbol("+"), .number(offset)]), .number(target)), kind: .squareRoot))
        }
        for (id, base, target, answer) in [("054", "2", "8", "3"), ("055", "3", "81", "4")] {
            cases.append(Case(id: "CAS-SOL-" + id, input: "\(base)^x=\(target)", expected: [answer], snapshot: snapshot(.power([.number(base)], [x]), .number(target)), kind: .integerExponential))
        }
        cases.append(Case(id: "CAS-SOL-056", input: "exp(x)=exp(2)", expected: ["2"], snapshot: snapshot(.power([.variable("e")], [x]), .power([.variable("e")], [.number("2")])), kind: .sameBase))
        cases.append(Case(id: "CAS-SOL-057", input: "log(x,10)=2", expected: ["100"], snapshot: snapshot(.log(base: [.number("10")], argument: [x]), .number("2")), kind: .logarithm))
        cases.append(Case(id: "CAS-SOL-058", input: "ln(x)=1", expected: ["E"], snapshot: snapshot(.function("ln", [x], close: .real), .number("1")), kind: .logarithm))
        cases.append(Case(id: "CAS-SOL-059", input: "abs(x)=3", expected: ["-3", "3"], snapshot: snapshot(.abs([x], close: .real), .number("3")), kind: .absolute))
        cases.append(Case(id: "CAS-SOL-060", input: "abs(x-2)=5", expected: ["-3", "7"], snapshot: snapshot(.abs(minus("2"), close: .real), .number("5")), kind: .absolute))
        let skipped = Set(report.results.filter { $0.outcome == "skipped" }.compactMap(\.id))
        XCTAssertEqual(cases.count, 14)
        XCTAssertEqual(Set(cases.map(\.id)), skipped)
        for item in cases {
            let problem = try XCTUnwrap(bank.problems.first { $0.id == item.id })
            XCTAssertEqual(problem.input, item.input, item.id)
            XCTAssertEqual(problem.expected, item.expected, item.id)
            let answer: String
            switch item.kind {
            case .rational: answer = try LinearRationalEquation.solve(item.snapshot)
            case .squareRoot: answer = try LinearSquareRootEquation.solve(item.snapshot)
            case .integerExponential: answer = try IntegerExponentialEquation.solve(item.snapshot)
            case .sameBase: answer = try SameBaseExponentialEquation.solve(item.snapshot)
            case .absolute: answer = try LinearAbsoluteEquation.solve(item.snapshot)
            case .logarithm:
                let request = try NumericLogEquation.compile(item.snapshot)
                let upper = item.id == "CAS-SOL-057" ? 200.0 : 4.0
                guard case let .root(value, residual) = request.solve(lower: 1, upper: upper) else { XCTFail("missing root: \(item.id)"); continue }
                let expected = item.id == "CAS-SOL-057" ? 100.0 : Foundation.exp(1)
                XCTAssertEqual(value, expected, accuracy: 1e-8, item.id)
                XCTAssertLessThanOrEqual(residual, 1e-10, item.id)
                continue
            }
            XCTAssertEqual(answer, "x = " + item.expected.joined(separator: ", "), item.id)
        }
    }
}
