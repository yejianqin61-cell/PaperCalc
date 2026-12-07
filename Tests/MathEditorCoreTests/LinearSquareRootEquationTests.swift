import XCTest
@testable import MathEditorCore

final class LinearSquareRootEquationTests: XCTestCase {
    private func equation(_ body: [FormulaNode], _ target: [FormulaNode], reversed: Bool = false) -> EditorSnapshot {
        let radical = FormulaNode.radical(index: nil, radicand: body)
        return EditorSnapshot(expression: reversed ? target + [.operatorSymbol("="), radical] : [radical, .operatorSymbol("=")] + target, cursor: Cursor())
    }
    func testCASReferencesAndSwappedSides() throws {
        for (offset, target, expected) in [("0", "3", "9"), ("1", "2", "3"), ("2", "4", "14"), ("3", "5", "22")] {
            let body: [FormulaNode] = [.variable("x"), .operatorSymbol("+"), .number(offset)]
            for reversed in [false, true] {
                XCTAssertEqual(try LinearSquareRootEquation.solve(equation(body, [.number(target)], reversed: reversed)), "x = \(expected)")
            }
        }
    }
    func testNegativeTargetAndScaledRadicand() throws {
        let body: [FormulaNode] = [.number("2"), .variable("x"), .operatorSymbol("+"), .number("1")]
        XCTAssertEqual(try LinearSquareRootEquation.solve(equation(body, [.number("2")])), "x = 3/2")
        XCTAssertEqual(try LinearSquareRootEquation.solve(equation(body, [.operatorSymbol("-"), .number("2")])), "无实数解")
        XCTAssertEqual(try LinearSquareRootEquation.solve(equation(body, [.number("0")])), "x = -1/2")
        XCTAssertFalse(LinearSquareRootEquation.isCandidate(equation([.power([.variable("x")], [.number("2")])], [.number("1")])))
    }
}
