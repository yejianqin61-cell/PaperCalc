import XCTest
import PaperCalcUI

final class ComplexCalculatorModelTests: XCTestCase {
    func testInputOperationAndErrors() {
        var model = ComplexCalculatorModel()
        model.setValue("1", field: .realA); model.setValue("2", field: .imaginaryA)
        model.setValue("3", field: .realB); model.setValue("-4", field: .imaginaryB)
        model.setOperation(.multiply); model.calculate()
        XCTAssertEqual(model.result, "11 + 2i")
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
}
