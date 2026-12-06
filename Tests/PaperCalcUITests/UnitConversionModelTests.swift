import XCTest
import PaperCalcUI

final class UnitConversionModelTests: XCTestCase {
    func testImperialMassConversion() {
        var model = UnitConversionModel()
        model.setCategory(.mass)
        model.setFrom(.pound)
        model.setTo(.ounce)
        model.setInput("2")
        model.calculate()
        XCTAssertEqual(model.result, "32")
    }
    func testImperialLengthConversion() {
        var model = UnitConversionModel()
        model.setFrom(.mile)
        model.setTo(.foot)
        model.setInput("1")
        model.calculate()
        XCTAssertEqual(model.result, "5280")
    }
    func testAreaAndVolumeCategories() {
        var model = UnitConversionModel()
        model.setCategory(.area); model.setInput("1/2"); model.calculate()
        XCTAssertEqual(model.result, "5000")
        model.setCategory(.volume)
        XCTAssertNil(model.result)
        model.calculate()
        XCTAssertEqual(model.result, "500")
        model.setTo(.squareMetre)
        XCTAssertEqual(model.to, .millilitre)
    }
    func testMassAndTimeCategorySwitch() {
        var model = UnitConversionModel()
        model.setCategory(.mass)
        model.setInput("3/2")
        model.calculate()
        XCTAssertEqual(model.result, "1500")
        model.setCategory(.time)
        XCTAssertNil(model.result)
        model.calculate()
        XCTAssertEqual(model.result, "90")
        model.setTo(.gram)
        XCTAssertEqual(model.to, .minute)
    }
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
