import XCTest
import PaperCalcUI

final class VectorCalculatorModelTests: XCTestCase {
    func testUnitVectorUsesOnlyAAndReportsZeroOrIrrationalLength() {
        var model = VectorCalculatorModel()
        model.setDimension(2)
        model.setOperation(.normalize)
        model.setValue("3", vector: .a, index: 0)
        model.setValue("4", vector: .a, index: 1)
        model.calculate()
        XCTAssertEqual(model.result, "(3/5, 4/5)")
        model.setValue("0", vector: .a, index: 0)
        model.setValue("0", vector: .a, index: 1)
        model.calculate()
        XCTAssertEqual(model.error, "零向量没有单位方向")
        model.setValue("1", vector: .a, index: 0)
        model.setValue("1", vector: .a, index: 1)
        model.calculate()
        XCTAssertNil(model.error)
        XCTAssertEqual(model.result, "(1/2*sqrt(2), 1/2*sqrt(2))")
    }
    func testMagnitudeNeedsOnlyA() {
        var model = VectorCalculatorModel()
        model.setDimension(2)
        model.setValue("1", vector: .a, index: 0); model.setValue("1", vector: .a, index: 1)
        model.setOperation(.magnitude); model.calculate()
        XCTAssertEqual(model.result, "sqrt(2)")
        model.setValue("1001", vector: .a, index: 0); model.calculate()
        XCTAssertNil(model.result)
        XCTAssertEqual(model.error, "向量模长的根式超出精确支持范围")
        model.setValue("3000000000", vector: .a, index: 0)
        model.setValue("4000000000", vector: .a, index: 1)
        model.calculate()
        XCTAssertEqual(model.result, "5000000000")
        XCTAssertNil(model.error)
        model.setValue("3000000000", vector: .a, index: 1)
        model.calculate()
        XCTAssertEqual(model.result, "3000000000*sqrt(2)")
        model.setValue("3000000000/7", vector: .a, index: 0)
        model.setValue("4000000000/7", vector: .a, index: 1)
        model.calculate()
        XCTAssertEqual(model.result, "5000000000/7")
        model.setValue("1000000000/7", vector: .a, index: 0)
        model.setValue("4000000000/21", vector: .a, index: 1)
        model.calculate()
        XCTAssertEqual(model.result, "5000000000/21")
    }
    func testScalarMultiplicationDoesNotRequireB() {
        var model = VectorCalculatorModel()
        for (index, value) in ["1", "-2", "1/2"].enumerated() { model.setValue(value, vector: .a, index: index) }
        model.setOperation(.scale); model.setScalar("-2"); model.calculate()
        XCTAssertEqual(model.result, "(-2, 4, -1)")
        model.setScalar("1/0"); XCTAssertNil(model.result); model.calculate()
        XCTAssertNotNil(model.error)
    }
    func testInputOperationsAndValidation() {
        var model = VectorCalculatorModel()
        for (index, value) in ["1", "2", "3"].enumerated() { model.setValue(value, vector: .a, index: index) }
        for (index, value) in ["4", "5", "6"].enumerated() { model.setValue(value, vector: .b, index: index) }
        model.calculate()
        XCTAssertEqual(model.result, "32")
        model.setOperation(.cross)
        XCTAssertNil(model.result)
        model.calculate()
        XCTAssertEqual(model.result, "(-3, 6, -3)")
        model.setOperation(.add)
        model.calculate()
        XCTAssertEqual(model.result, "(5, 7, 9)")
        model.setOperation(.subtract); model.calculate()
        XCTAssertEqual(model.result, "(-3, -3, -3)")
        model.setValue("1/0", vector: .b, index: 1)
        model.calculate()
        XCTAssertNil(model.result)
        XCTAssertEqual(model.invalidCell?.vector, .b)
        XCTAssertEqual(model.invalidCell?.index, 1)
        XCTAssertNotNil(model.error)
    }

    func testDraftsAndCrossDimension() {
        var model = VectorCalculatorModel()
        model.setValue("7", vector: .a, index: 2)
        model.setDimension(2)
        model.setOperation(.cross)
        model.calculate()
        XCTAssertEqual(model.error, "叉积需要三维向量")
        model.setDimension(3)
        XCTAssertEqual(model.value(.a, index: 2), "7")
        XCTAssertNil(model.error)
        model.setDimension(7)
        XCTAssertEqual(model.dimension, 3)
    }
}
