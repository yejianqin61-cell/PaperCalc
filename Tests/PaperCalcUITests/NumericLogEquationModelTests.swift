import XCTest
import MathEditorCore
@testable import PaperCalcUI

final class NumericLogEquationModelTests: XCTestCase {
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
        XCTAssertEqual(model.result, "在此区间内未收敛，或数值精度不足")
    }
}
