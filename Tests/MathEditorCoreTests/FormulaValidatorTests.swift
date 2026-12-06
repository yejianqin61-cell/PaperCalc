import XCTest
@testable import MathEditorCore

final class FormulaValidatorTests: XCTestCase {
    private func validate(_ nodes: [FormulaNode]) -> [FormulaDiagnostic] {
        FormulaValidator.validate(EditorSnapshot(expression: nodes, cursor: Cursor()))
    }

    func testMissingStructuredOperandsAndLocations() {
        let examples: [[FormulaNode]] = [
            [.fraction([], [.number("1")])], [.power([.number("2")], [])],
            [.radical(index: nil, radicand: [])], [.function("sin", [], close: .ghost)],
            [.paren([], close: .ghost)]
        ]
        for nodes in examples { XCTAssertEqual(validate(nodes).first?.kind, .missingOperand) }
        let fraction = validate([.fraction([.number("1")], [])])
        XCTAssertEqual(fraction.first?.cursor, Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 0))
        let valid: [[FormulaNode]] = [[], [.number("1")], [.fraction([.number("1")], [.number("2")])], [.function("sin", [.number("1")], close: .ghost)]]
        for nodes in valid {
            XCTAssertTrue(validate(nodes).isEmpty)
        }
    }

    func testLiteralZeroDenominatorAndFalsePositives() {
        for zero in ["0", "0.00", "000"] {
            XCTAssertEqual(validate([.fraction([.number("1")], [.number(zero)])]).first?.kind, .zeroDenominator)
            XCTAssertEqual(validate([.number("1"), .operatorSymbol("/"), .number(zero)]).first?.kind, .zeroDenominator)
        }
        let valid: [[FormulaNode]] = [[.number("1")], [.number("0.01")], [.variable("A")], [.number("0"), .operatorSymbol("+"), .number("1")]]
        for denominator in valid {
            XCTAssertTrue(validate([.fraction([.number("1")], denominator)]).isEmpty)
        }
        let postfixCases: [[FormulaNode]] = [
            [.number("1"), .operatorSymbol("/"), .number("0"), .operatorSymbol("!")],
            [.number("1"), .operatorSymbol("/"), .number("0"), .operatorSymbol("nCr"), .number("0")],
            [.number("1"), .operatorSymbol("/"), .number("0"), .operatorSymbol("nPr"), .number("0")]
        ]
        for nodes in postfixCases { XCTAssertTrue(validate(nodes).isEmpty) }
        let negativeZero: [FormulaNode] = [.number("1"), .operatorSymbol("/"), .operatorSymbol("-"), .number("0")]
        XCTAssertEqual(validate(negativeZero).first?.kind, .zeroDenominator)
    }

    func testTrailingOperatorsAndLegalExpressions() {
        for op in ["+", "-", "/", "nCr"] {
            XCTAssertEqual(validate([.number("2"), .operatorSymbol(op)]).first?.kind, .missingOperand)
        }
        let valid: [[FormulaNode]] = [[.number("2")], [.number("2"), .number("3")], [.variable("x"), .operatorSymbol("=")], [.paren([.number("2")], close: .ghost)]]
        for nodes in valid {
            XCTAssertTrue(validate(nodes).isEmpty)
        }
    }
}
