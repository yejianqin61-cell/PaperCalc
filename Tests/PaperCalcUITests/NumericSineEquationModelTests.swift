import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class NumericSineEquationModelTests: XCTestCase {
    func testRestoredDraftStartsWithoutOldResult() throws {
        let sine = FormulaNode.function("sin", [.variable("x")], close: .real)
        let snapshot = EditorSnapshot(expression: [sine, .operatorSymbol("="), .fraction([.number("1")], [.number("2")])], cursor: Cursor())
        let equation = try NumericTrigonometricEquation.compile(snapshot, degrees: true)
        var restored = NumericSineEquationModel(equation: equation, lower: " 0 ", upper: "180")
        XCTAssertEqual(restored.lower, " 0 ")
        XCTAssertEqual(restored.upper, "180")
        XCTAssertNil(restored.result)
        restored.solve()
        XCTAssertEqual(restored.result, "x ≈ 30")
    }
    func testFractionEndpointsAndInvalidDenominator() throws {
        let sine = FormulaNode.function("sin", [.variable("x")], close: .real)
        let snapshot = EditorSnapshot(expression: [sine, .operatorSymbol("="), .fraction([.number("1")], [.number("2")])], cursor: Cursor())
        var model = NumericSineEquationModel(equation: try NumericTrigonometricEquation.compile(snapshot, degrees: false))
        model.setLower(" +1/3 "); model.setUpper("2/3"); model.solve()
        guard let result = model.result, result.hasPrefix("x ≈ "), let root = Double(result.dropFirst(4)) else { return XCTFail("missing root") }
        XCTAssertEqual(root, Double.pi / 6, accuracy: 1e-10)
        model.setUpper("1/0"); model.solve()
        XCTAssertEqual(model.result, "请输入有效的区间端点")
        model.setUpper("1e0"); model.solve()
        XCTAssertTrue(model.result?.hasPrefix("x ≈ ") == true)
    }
    func testProvenNoRealRootsIsDistinctFromUnbracketed() throws {
        let sine = FormulaNode.function("sin", [.variable("x")], close: .real)
        let snapshot = EditorSnapshot(expression: [sine, .operatorSymbol("="), .number("2")], cursor: Cursor())
        var model = NumericSineEquationModel(equation: try NumericTrigonometricEquation.compile(snapshot, degrees: false))
        model.setLower("-1"); model.setUpper("1"); model.solve()
        XCTAssertEqual(model.result, "无实数解")
    }
    func testCancellationDoesNotDisplayFalseRoot() throws {
        let argument: [FormulaNode] = [.variable("x"), .operatorSymbol("-"), .number("1")]
        let rhs: [FormulaNode] = [.number("9007199254740993"), .variable("x"), .operatorSymbol("-"), .number("9007199254740992")]
        let snapshot = EditorSnapshot(expression: [.function("sin", argument, close: .real), .operatorSymbol("=")] + rhs, cursor: Cursor())
        var model = NumericSineEquationModel(equation: try NumericTrigonometricEquation.compile(snapshot, degrees: false))
        model.setLower("1"); model.setUpper("1.00000000001"); model.solve()
        XCTAssertEqual(model.result, "在此区间内未收敛")
    }
    func testCosineEqualsXThroughModel() throws {
        let snapshot = EditorSnapshot(expression: [.function("cos", [.variable("x")], close: .real), .operatorSymbol("="), .variable("x")], cursor: Cursor())
        var model = NumericSineEquationModel(equation: try NumericTrigonometricEquation.compile(snapshot, degrees: false))
        model.setLower("0"); model.setUpper("1"); model.solve()
        guard let text = model.result, text.hasPrefix("x ≈ "), let value = Double(text.dropFirst(4)) else { return XCTFail("missing result") }
        XCTAssertEqual(value, 0.7390851332151607, accuracy: 1e-10)
    }
    func testDisplayedRootRetainsResidualForLargeSlope() throws {
        let argument: [FormulaNode] = [.number("1000"), .variable("x")]
        let snapshot = EditorSnapshot(expression: [.function("sin", argument, close: .real), .operatorSymbol("="), .fraction([.number("1")], [.number("2")])], cursor: Cursor())
        let equation = try NumericTrigonometricEquation.compile(snapshot, degrees: false)
        var model = NumericSineEquationModel(equation: equation)
        model.setLower("0.6288"); model.setUpper("0.6289"); model.solve()
        guard let text = model.result, text.hasPrefix("x ≈ "), let displayed = Double(text.dropFirst(4)),
              let residual = equation.residual(at: displayed) else { return XCTFail("\(String(describing: model.result))") }
        XCTAssertLessThanOrEqual(residual, 1e-10)
        XCTAssertGreaterThan(text.count, "x ≈ 0.628842129494".count)
    }
    func testLinearArgumentThroughModel() throws {
        let argument: [FormulaNode] = [.number("2"), .variable("x"), .operatorSymbol("+"), .number("1")]
        let snapshot = EditorSnapshot(expression: [.function("sin", argument, close: .real), .operatorSymbol("="), .number("0")], cursor: Cursor())
        var model = NumericSineEquationModel(equation: try NumericTrigonometricEquation.compile(snapshot, degrees: false))
        model.setLower("-1"); model.setUpper("0"); model.solve()
        XCTAssertEqual(model.result, "x ≈ -0.5")
    }
    func testCosineThroughModel() throws {
        let cosine = FormulaNode.function("cos", [.variable("x")], close: .real)
        let half = FormulaNode.fraction([.number("1")], [.number("2")])
        let snapshot = EditorSnapshot(expression: [cosine, .operatorSymbol("="), half], cursor: Cursor())
        var model = NumericSineEquationModel(equation: try NumericTrigonometricEquation.compile(snapshot, degrees: true))
        model.setLower("0"); model.setUpper("90"); model.solve()
        XCTAssertEqual(model.result, "x ≈ 60")
        XCTAssertEqual(model.equation.function.rawValue, "cos")
    }
    func testIntervalSearchAndEditing() throws {
        let sine = FormulaNode.function("sin", [.variable("x")], close: .real)
        let snapshot = EditorSnapshot(expression: [sine, .operatorSymbol("="), .fraction([.number("1")], [.number("2")])], cursor: Cursor())
        let original = NumericSineEquationModel(equation: try NumericSineEquation.compile(snapshot, degrees: true))
        XCTAssertEqual(original.equation.function, .sine)
        var model = NumericSineEquationModel(equation: try NumericTrigonometricEquation.compile(snapshot, degrees: true))
        model.solve(); XCTAssertEqual(model.result, "请输入有效的区间端点")
        model.setLower("0"); model.setUpper("90"); model.solve()
        XCTAssertEqual(model.result, "x ≈ 30")
        model.setUpper("180"); model.solve()
        XCTAssertEqual(model.result, "x ≈ 30")
        model.setUpper("10"); XCTAssertNil(model.result)
        model.solve(); XCTAssertEqual(model.result, "未找到夹逼区间，无法判断是否有解")
        model.setLower("20"); model.solve()
        XCTAssertEqual(model.result, "区间无效：下限须小于上限，端点和表达式值的绝对值不超过 1000000")
    }
}
