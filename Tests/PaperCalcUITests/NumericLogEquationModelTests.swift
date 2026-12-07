import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class NumericLogEquationModelTests: XCTestCase {
    func testReciprocalBaseWithScientificNotationEndpoints() throws {
        let node = FormulaNode.log(base: [.fraction([.number("1")], [.number("1000")])], argument: [.variable("x")])
        let equation = try NumericLogEquation.compile(EditorSnapshot(expression: [node, .operatorSymbol("="), .number("1")], cursor: Cursor()))
        var model = NumericLogEquationModel(equation: equation, lower: "5e-4", upper: "2e-3")
        model.solve()
        guard let text = model.result, text.hasPrefix("x ≈ "), let value = Double(text.dropFirst(4)) else { return XCTFail("missing root") }
        XCTAssertEqual(value, 0.001, accuracy: 1e-10)
        XCTAssertLessThanOrEqual(try XCTUnwrap(equation.residual(at: value)), 1e-10)
        model.setLower("0e0")
        model.solve()
        XCTAssertEqual(model.result, "区间包含对数未定义的值")
    }
    func testReciprocalBaseFromEditorKeys() async throws {
        try await MainActor.run {
            let editor = CalculatorScreenModel(enableAnimation: false)
            for key in ["logₐ", "1", "▭/▭", "2", "→", "→", "x", "→", "方程＝", "3"] { editor.sendKey(key) }
            let equation = try NumericLogEquation.compile(editor.snapshot)
            XCTAssertEqual(equation.base, .reciprocal)
            XCTAssertEqual(equation.integerBase, 2)
            var model = NumericLogEquationModel(equation: equation, lower: "0.05", upper: "1")
            model.solve()
            guard let text = model.result, text.hasPrefix("x ≈ "), let value = Double(text.dropFirst(4)) else { return XCTFail("missing root") }
            XCTAssertEqual(value, 0.125, accuracy: 1e-9)
            XCTAssertLessThanOrEqual(try XCTUnwrap(equation.residual(at: value)), 1e-10)
        }
    }
    func testReciprocalBaseThroughModel() throws {
        let node = FormulaNode.log(base: [.fraction([.number("1")], [.number("2")])], argument: [.variable("x")])
        let equation = try NumericLogEquation.compile(EditorSnapshot(expression: [node, .operatorSymbol("="), .number("3")], cursor: Cursor()))
        var model = NumericLogEquationModel(equation: equation, lower: "0.05", upper: "1")
        model.solve()
        guard let text = model.result, text.hasPrefix("x ≈ "), let value = Double(text.dropFirst(4)) else { return XCTFail("missing root") }
        XCTAssertEqual(value, 0.125, accuracy: 1e-9)
        XCTAssertLessThanOrEqual(try XCTUnwrap(equation.residual(at: value)), 1e-10)
    }
    func testIntegerBaseFromEditorKeys() async throws {
        try await MainActor.run {
            let editor = CalculatorScreenModel(enableAnimation: false)
            for key in ["logₐ", "2", "→", "x", "→", "方程＝", "3"] { editor.sendKey(key) }
            let equation = try NumericLogEquation.compile(editor.snapshot)
            XCTAssertEqual(equation.integerBase, 2)
            var model = NumericLogEquationModel(equation: equation, lower: "1", upper: "16")
            model.solve()
            guard let text = model.result, text.hasPrefix("x ≈ "), let value = Double(text.dropFirst(4)) else { return XCTFail("missing root") }
            XCTAssertEqual(value, 8, accuracy: 1e-9)
            XCTAssertLessThanOrEqual(try XCTUnwrap(equation.residual(at: value)), 1e-10)
        }
    }
    func testCommonLogarithmFromEditorKeys() async throws {
        try await MainActor.run {
            let editor = CalculatorScreenModel(enableAnimation: false)
            for key in ["log", "x", ")", "方程＝", "1"] { editor.sendKey(key) }
            let equation = try NumericLogEquation.compile(editor.snapshot)
            var model = NumericLogEquationModel(equation: equation, lower: "1", upper: "100")
            model.solve()
            XCTAssertEqual(model.result, "x ≈ 10")
        }
    }
    func testCommonLogarithmThroughModel() throws {
        let snapshot = EditorSnapshot(expression: [.function("log", [.variable("x")], close: .real), .operatorSymbol("="), .number("1")], cursor: Cursor())
        let equation = try NumericLogEquation.compile(snapshot)
        var model = NumericLogEquationModel(equation: equation, lower: "1", upper: "100")
        model.solve()
        XCTAssertEqual(model.result, "x ≈ 10")
        XCTAssertEqual(equation.base, .common)
    }
    func testNonzeroUnderflowIsNotMistakenForDomainBoundary() throws {
        let snapshot = EditorSnapshot(expression: [.log(base: nil, argument: [.variable("x")]), .operatorSymbol("="), .number("1")], cursor: Cursor())
        var model = NumericLogEquationModel(equation: try NumericLogEquation.compile(snapshot), lower: "1e-1000", upper: "4")
        model.solve()
        XCTAssertEqual(model.result, "请输入有效的区间端点")
        model.setLower("0e-1000"); model.solve()
        XCTAssertEqual(model.result, "区间包含对数未定义的值")
        XCTAssertNil(NumericSearchPresentation.endpoint("-1e-1000"))
        XCTAssertEqual(NumericSearchPresentation.endpoint("+0e-1000"), 0)
        XCTAssertNotEqual(try XCTUnwrap(NumericSearchPresentation.endpoint("5e-324")), 0)
    }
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
