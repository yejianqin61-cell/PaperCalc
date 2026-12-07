import XCTest
import Foundation
@testable import MathEditorCore

final class LinearSystemSolverTests: XCTestCase {
    func testThreeVariableIndependentReferences() throws {
        struct Reference: Decodable {
            struct Example: Decodable { let rows: [[Int]]; let kind: String; let values: [String] }
            let cases: [Example]
        }
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/linear-system-3-reference.json"))
        let reference = try JSONDecoder().decode(Reference.self, from: data)
        XCTAssertEqual(reference.cases.count, 300)
        for example in reference.cases {
            let expected: LinearSystemSolver.Result
            switch example.kind {
            case "unique": expected = .unique(example.values)
            case "infinite": expected = .infinitelyMany
            case "inconsistent": expected = .inconsistent
            default: XCTFail("unexpected reference kind: \(example.kind)"); continue
            }
            let rows = example.rows.map { $0.map(String.init) }
            XCTAssertEqual(try LinearSystemSolver.solve(augmentedRows: rows), expected, "\(rows)")
        }
    }
    func testAllSmallTwoVariableSystemsAgainstDeterminants() throws {
        func rational(_ numerator: Int, _ denominator: Int) -> String {
            if numerator == 0 { return "0" }
            var a = abs(numerator), b = abs(denominator)
            while b != 0 { (a, b) = (b, a % b) }
            let n = (denominator < 0 ? -numerator : numerator) / a, d = abs(denominator) / a
            return d == 1 ? String(n) : "\(n)/\(d)"
        }
        for a in -1...1 { for b in -1...1 { for c in -1...1 {
            for d in -1...1 { for e in -1...1 { for f in -1...1 {
                let determinant = a * e - b * d
                let dx = c * e - b * f, dy = a * f - c * d
                let expected: LinearSystemSolver.Result
                if determinant != 0 { expected = .unique([rational(dx, determinant), rational(dy, determinant)]) }
                else if dx != 0 || dy != 0 || (a == 0 && b == 0 && c != 0) || (d == 0 && e == 0 && f != 0) { expected = .inconsistent }
                else { expected = .infinitelyMany }
                let rows = [[a, b, c], [d, e, f]].map { $0.map(String.init) }
                XCTAssertEqual(try LinearSystemSolver.solve(augmentedRows: rows), expected, "\(rows)")
            } } }
        } } }
    }
    func testUniqueSolutionsAndPivoting() throws {
        XCTAssertEqual(try LinearSystemSolver.solve(augmentedRows: [["1", "1", "5"], ["1", "-1", "1"]]), .unique(["3", "2"]))
        XCTAssertEqual(try LinearSystemSolver.solve(augmentedRows: [["0", "2", "1"], ["3", "1", "2"]]), .unique(["1/2", "1/2"]))
        XCTAssertEqual(try LinearSystemSolver.solve(augmentedRows: [["0", "1", "1", "5"], ["1", "0", "1", "4"], ["1", "1", "0", "3"]]), .unique(["1", "2", "3"]))
        XCTAssertEqual(try LinearSystemSolver.solve(augmentedRows: [["1/2", "1", "1"], ["1", "-1/3", "0"]]), .unique(["2/7", "6/7"]))
    }
    func testFiniteDecimalsRemainExact() throws {
        XCTAssertEqual(try LinearSystemSolver.solve(augmentedRows: [["0.5", "1", "1"], ["1", "-0.5", "0"]]), .unique(["2/5", "4/5"]))
        XCTAssertEqual(try LinearSystemSolver.solve(augmentedRows: [[".5", "-0.25", "0.75"], ["1.", "0", "1"]]), .unique(["1", "-1"]))
        XCTAssertEqual(try LinearSystemSolver.solve(augmentedRows: [["0.1", "0.2", "0.3"], ["0.2", "0.4", "0.6"]]), .infinitelyMany)
        XCTAssertEqual(try LinearSystemSolver.solve(augmentedRows: [["0.1", "0.2", "0.3"], ["0.2", "0.4", "0.7"]]), .inconsistent)
    }
    func testPastedWhitespaceAndExplicitPlus() throws {
        let rows = [[" +0.5 ", " +1 ", " 1 "], ["\t1", " -0.5 ", " +0\n"]]
        XCTAssertEqual(try LinearSystemSolver.solve(augmentedRows: rows), .unique(["2/5", "4/5"]))
        for invalid in ["+", "+-1", "++1", "1 / 2", " "] {
            XCTAssertFalse(LinearSystemSolver.isValidCoefficient(invalid))
        }
    }
    func testSingularSystems() throws {
        XCTAssertEqual(try LinearSystemSolver.solve(augmentedRows: [["1", "1", "2"], ["2", "2", "5"]]), .inconsistent)
        XCTAssertEqual(try LinearSystemSolver.solve(augmentedRows: [["1", "1", "2"], ["2", "2", "4"]]), .infinitelyMany)
        XCTAssertEqual(try LinearSystemSolver.solve(augmentedRows: [["0", "0", "0", "0"], ["1", "0", "0", "1"], ["0", "0", "0", "1"]]), .inconsistent)
        XCTAssertEqual(try LinearSystemSolver.solve(augmentedRows: [["0", "0", "0"], ["0", "0", "0"]]), .infinitelyMany)
    }
    func testRejectsInvalidAndOutOfRangeInput() {
        for rows in [[["1", "2"]], [["1", "2", "3"], ["1", "2"]], [["1", "1/0", "2"], ["1", "1", "1"]], [["x", "1", "2"], ["1", "1", "1"]], [[".", "1", "2"], ["1", "1", "1"]], [["1.2.3", "1", "2"], ["1", "1", "1"]]] {
            XCTAssertThrowsError(try LinearSystemSolver.solve(augmentedRows: rows))
        }
        XCTAssertThrowsError(try LinearSystemSolver.solve(augmentedRows: [["999999999999999999999999", "1", "2"], ["1", "1", "1"]]))
    }
}
