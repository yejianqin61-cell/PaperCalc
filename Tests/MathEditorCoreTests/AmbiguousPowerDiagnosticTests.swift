import XCTest
@testable import MathEditorCore

final class AmbiguousPowerDiagnosticTests: XCTestCase {
    private let power = FormulaNode.power([.number("3")], [.number("2")])

    func testPrefixNegativePowerWarningIsNonBlocking() {
        let cases: [[FormulaNode]] = [
            [.operatorSymbol("-"), power],
            [.number("1"), .operatorSymbol("*"), .operatorSymbol("-"), power],
            [.paren([.operatorSymbol("-"), power], close: .real)]
        ]
        for nodes in cases {
            let warning = FormulaValidator.validate(EditorSnapshot(expression: nodes, cursor: Cursor())).first
            XCTAssertEqual(warning?.kind, .ambiguousNegativePower)
            XCTAssertEqual(warning?.severity, .l3)
            XCTAssertEqual(warning?.blocksCalculation, false)
        }
    }

    func testBinarySubtractionAndExplicitNegativeBaseDoNotWarn() {
        let cases: [[FormulaNode]] = [
            [.number("1"), .operatorSymbol("-"), power],
            [.power([.operatorSymbol("-"), .number("3")], [.number("2")])],
            [.operatorSymbol("-"), .number("3")]
        ]
        for nodes in cases {
            XCTAssertFalse(FormulaValidator.validate(EditorSnapshot(expression: nodes, cursor: Cursor())).contains { $0.kind == .ambiguousNegativePower })
        }
    }

    func testBlockingErrorComesBeforeWarning() {
        let nodes: [FormulaNode] = [.operatorSymbol("-"), power, .operatorSymbol("/"), .number("0")]
        let diagnostics = FormulaValidator.validate(EditorSnapshot(expression: nodes, cursor: Cursor()))
        XCTAssertEqual(diagnostics.first?.kind, .zeroDenominator)
        XCTAssertTrue(diagnostics.contains { $0.kind == .ambiguousNegativePower })
    }

    func testNestedPowerWarnsAtOuterExponent() {
        let nested = FormulaNode.power([.number("2")], [power])
        let cases: [([FormulaNode], [CursorPath])] = [
            ([nested], [CursorPath(atom: 0, slot: .exponent)]),
            ([.number("1"), .operatorSymbol("+"), nested], [CursorPath(atom: 2, slot: .exponent)]),
            ([.fraction([nested], [.number("1")])], [CursorPath(atom: 0, slot: .numerator), CursorPath(atom: 0, slot: .exponent)])
        ]
        for (nodes, path) in cases {
            let warning = FormulaValidator.validate(EditorSnapshot(expression: nodes, cursor: Cursor())).first
            XCTAssertEqual(warning?.kind, .nestedPower)
            XCTAssertEqual(warning?.cursor, Cursor(path: path, position: 0))
            XCTAssertEqual(warning?.blocksCalculation, false)
        }
    }

    func testNestedPowerDoesNotWarnWhenGroupingIsExplicit() {
        let cases: [[FormulaNode]] = [
            [power],
            [.power([.number("2")], [.paren([power], close: .real)])],
            [.power([power], [.number("2")])]
        ]
        for nodes in cases {
            XCTAssertFalse(FormulaValidator.validate(EditorSnapshot(expression: nodes, cursor: Cursor())).contains { $0.kind == .nestedPower })
        }
    }
}
