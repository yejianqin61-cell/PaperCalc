import XCTest
import PaperCalcUI

final class UnitConversionModelTests: XCTestCase {
    func testDecimalSwitchPrecisionAndInvalidation() {
        var model = UnitConversionModel()
        model.setInput("1/3")
        model.calculate()
        XCTAssertEqual(model.result, "100/3")
        XCTAssertTrue(model.canToggleFormat)
        model.toggleFormat()
        XCTAssertEqual(model.result, "≈33.33333333")
        model.setDisplayPrecision(20)
        XCTAssertEqual(model.result, "≈33.333333333333333333")
        model.toggleFormat()
        XCTAssertEqual(model.result, "100/3")
        model.setInput("1")
        XCTAssertNil(model.result)
        model.calculate()
        XCTAssertEqual(model.result, "100")
        XCTAssertFalse(model.canToggleFormat)
        XCTAssertFalse(model.isShowingDecimal)
    }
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
