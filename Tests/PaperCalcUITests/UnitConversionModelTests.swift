import XCTest
import PaperCalcUI

final class UnitConversionModelTests: XCTestCase {
    func testConversionSwitchAndValidation() {
        var model = UnitConversionModel()
        model.setInput("1/2")
        model.calculate()
        XCTAssertEqual(model.result, "50")
        model.swapUnits()
        XCTAssertNil(model.result)
        model.calculate()
        XCTAssertEqual(model.result, "1/200")
        model.setCategory(.temperature)
        model.setInput("-273.16")
        model.calculate()
        XCTAssertEqual(model.error, "温度不能低于绝对零度")
        model.setInput("0")
        model.calculate()
        XCTAssertEqual(model.result, "32")
        XCTAssertNil(model.error)
    }
}
