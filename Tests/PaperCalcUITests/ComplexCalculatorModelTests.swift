import XCTest
import PaperCalcUI

final class ComplexCalculatorModelTests: XCTestCase {
    func testComplexSquareRootUsesOnlyA() {
        var model = ComplexCalculatorModel()
        model.setOperation(.complexSquareRoot)
        model.setValue("3", field: .realA); model.setValue("-4", field: .imaginaryA)
        model.calculate()
        XCTAssertEqual(model.result, "2 - i")
        model.setValue("1", field: .realA); model.setValue("1", field: .imaginaryA)
        model.calculate()
        XCTAssertEqual(model.error, "此根式暂不支持精确表示")
        XCTAssertNil(model.result)
    }
    func testSquareRootNeedsOnlyRealInput() {
        var model = ComplexCalculatorModel()
        model.setOperation(.squareRoot)
        model.setValue("-4", field: .realA)
        model.calculate()
        XCTAssertEqual(model.result, "2i")
        model.setValue("-2", field: .realA)
        model.calculate()
        XCTAssertEqual(model.result, "sqrt(2)i")
        model.setValue("-1001", field: .realA)
        model.calculate()
        XCTAssertNil(model.result)
        XCTAssertEqual(model.error, "此根式暂不支持精确表示")
        model.setOperation(.add)
        model.calculate()
        XCTAssertEqual(model.invalidField, .imaginaryA)
    }
    func testInputOperationAndErrors() {
        var model = ComplexCalculatorModel()
        model.setValue("1", field: .realA); model.setValue("2", field: .imaginaryA)
        model.setValue("3", field: .realB); model.setValue("-4", field: .imaginaryB)
        model.setOperation(.multiply); model.calculate()
        XCTAssertEqual(model.result, "11 + 2i")
        model.setOperation(.subtract); model.calculate()
        XCTAssertEqual(model.result, "-2 + 6i")
        model.setOperation(.divide); model.calculate()
        XCTAssertEqual(model.result, "-1/5 + 2/5i")
        model.setValue("0", field: .realB); model.setValue("0", field: .imaginaryB)
        XCTAssertNil(model.result)
        model.calculate()
        XCTAssertEqual(model.error, "复数除数不能为零")
        model.setValue("bad", field: .realA); model.calculate()
        XCTAssertEqual(model.invalidField, .realA)
        XCTAssertNotNil(model.error)
    }
    func testLargeRealDivisor() {
        var model = ComplexCalculatorModel()
        model.setValue("6000000000", field: .realA); model.setValue("8000000000", field: .imaginaryA)
        model.setValue("4000000000", field: .realB); model.setValue("0", field: .imaginaryB)
        model.setOperation(.divide); model.calculate()
        XCTAssertEqual(model.result, "3/2 + 2i")
        XCTAssertNil(model.error)
        model.setValue("0", field: .realB); model.setValue("4000000000", field: .imaginaryB)
        model.calculate()
        XCTAssertEqual(model.result, "2 - 3/2i")
        XCTAssertNil(model.error)
        model.setValue("3000000000", field: .realB); model.setValue("4000000000", field: .imaginaryB)
        model.calculate()
        XCTAssertEqual(model.result, "2")
    }
}
