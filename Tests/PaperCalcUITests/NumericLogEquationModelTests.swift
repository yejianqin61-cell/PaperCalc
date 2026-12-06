import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class NumericLogEquationModelTests: XCTestCase {
    func testScientificNotationDomainBoundary() throws {
        let argument: [FormulaNode] = [.number("10"), .variable("x"), .operatorSymbol("-"), .number("1")]
        let snapshot = EditorSnapshot(expression: [.log(base: nil, argument: argument), .operatorSymbol("="), .number("0")], cursor: Cursor())
        var model = NumericLogEquationModel(equation: try NumericLogEquation.compile(snapshot), lower: "1e-1", upper: "2")
        model.solve()
        XCTAssertEqual(model.result, "区间包含对数未定义的值")
    }
    func testNonDyadicFractionBoundaryUsesOriginalInput() throws {
        let argument: [FormulaNode] = [.number("3"), .variable("x"), .operatorSymbol("-"), .number("1")]
        let snapshot = EditorSnapshot(expression: [.log(base: nil, argument: argument), .operatorSymbol("="), .number("0")], cursor: Cursor())
        var model = NumericLogEquationModel(equation: try NumericLogEquation.compile(snapshot), lower: "1/3", upper: "2")
        model.solve()
        XCTAssertEqual(model.result, "区间包含对数未定义的值")
        model.setLower("3333333333333333/10000000000000000"); model.solve()
        XCTAssertEqual(model.result, "区间包含对数未定义的值")
        model.setLower("0.3333333333333334"); model.solve()
        XCTAssertEqual(model.result, "在此区间内未收敛，或数值精度不足")
        model.setLower("1/3"); model.setUpper("0"); model.solve()
        XCTAssertEqual(model.result, "区间无效：下限须小于上限，端点和表达式值的绝对值不超过 1000000")
    }
    func testFractionalDomainBoundary() throws {
        let argument: [FormulaNode] = [.number("2"), .variable("x"), .operatorSymbol("-"), .number("1")]
        let snapshot = EditorSnapshot(expression: [.log(base: nil, argument: argument), .operatorSymbol("="), .number("0")], cursor: Cursor())
        var model = NumericLogEquationModel(equation: try NumericLogEquation.compile(snapshot), lower: "1/2", upper: "2")
        model.solve()
        XCTAssertEqual(model.result, "区间包含对数未定义的值")
    }
    func testLogEquationFromEditorKeys() async throws {
        try await MainActor.run {
            let editor = CalculatorScreenModel(enableAnimation: false)
            for key in ["ln", "x", "→", "方程＝", "1"] { editor.sendKey(key) }
            let equation = try NumericLogEquation.compile(editor.snapshot)
            var search = NumericLogEquationModel(equation: equation, lower: "1", upper: "4")
            search.solve()
            guard let text = search.result, text.hasPrefix("x ≈ "), let root = Double(text.dropFirst(4)) else {
                return XCTFail("editor expression did not produce a root: \(editor.snapshot)")
            }
            XCTAssertEqual(root, Foundation.exp(1), accuracy: 1e-10)
        }
    }
    func testLogSearchAndDomain() throws {
        let snapshot = EditorSnapshot(expression: [.log(base: nil, argument: [.variable("x")]), .operatorSymbol("="), .number("1")], cursor: Cursor())
        let equation = try NumericLogEquation.compile(snapshot)
        var model = NumericLogEquationModel(equation: equation, lower: "1/1", upper: "4")
        model.solve()
        guard let text = model.result, text.hasPrefix("x ≈ "), let root = Double(text.dropFirst(4)) else { return XCTFail("missing root") }
        XCTAssertEqual(root, Foundation.exp(1), accuracy: 1e-10)
        XCTAssertLessThanOrEqual(try XCTUnwrap(equation.residual(at: root)), 1e-10)
        model.setLower("-1"); XCTAssertNil(model.result); model.solve()
        XCTAssertEqual(model.result, "区间包含对数未定义的值")
        model.setLower("0"); model.solve()
        XCTAssertEqual(model.result, "区间包含对数未定义的值")
    }
}
