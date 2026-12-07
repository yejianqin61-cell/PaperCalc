import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class FormulaAccessibilityTests: XCTestCase {
    func testEmptyAndNestedFormula() {
        XCTAssertEqual(FormulaAccessibility.description(of: []), "空公式")
        let formula: [FormulaNode] = [.fraction([.number("1")], [.power([.variable("x")], [.number("2")])]), .operatorSymbol("+"), .radical(index: nil, radicand: [])]
        XCTAssertEqual(FormulaAccessibility.description(of: formula), "分数，分子，1，分母，幂，底数，x，指数，2，幂结束，分数结束，加，平方根，被开方数，空公式，根式结束")
    }

    func testOpenDelimitersAndSpecializedStructuresAreDistinguishable() {
        XCTAssertEqual(FormulaAccessibility.description(of: [.paren([.variable("x")], close: .ghost)]), "左括号，x，括号未闭合")
        XCTAssertEqual(FormulaAccessibility.description(of: [.function("sin", [], close: .real)]), "函数 sin，参数，空公式，函数结束")
        XCTAssertEqual(FormulaAccessibility.description(of: [.log(base: nil, argument: [.number("2")])]), "自然对数，真数，2，对数结束")
        XCTAssertTrue(FormulaAccessibility.description(of: [.integral(lower: [], upper: [.number("1")], body: [.variable("x")], variable: "x")]).contains("下限，空公式，上限，1"))
    }

    func testCursorDescriptionIncludesNestedPathAndPosition() {
        XCTAssertEqual(FormulaAccessibility.cursorDescription(Cursor()), "光标位于主公式，第1个插入位置")
        let cursor = Cursor(path: [CursorPath(atom: 1, slot: .denominator), CursorPath(atom: 0, slot: .exponent)], position: 2)
        XCTAssertEqual(FormulaAccessibility.cursorDescription(cursor), "光标位于第2项的分母，第1项的指数，第3个插入位置")
    }
}
