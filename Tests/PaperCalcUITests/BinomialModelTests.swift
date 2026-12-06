import XCTest
import PaperCalcUI

final class BinomialModelTests: XCTestCase {
    func testDecimalPrecisionAndResultInvalidation() {
        var model = BinomialModel()
        model.setTrials("1"); model.setSuccesses("1"); model.setProbability("1/3")
        model.calculate()
        XCTAssertEqual(model.result, "1/3")
        XCTAssertTrue(model.canToggleFormat)
        model.toggleFormat()
        XCTAssertEqual(model.result, "≈0.3333333333")
        model.setDisplayPrecision(20)
        XCTAssertEqual(model.result, "≈0.33333333333333333333")
        model.toggleFormat()
        XCTAssertEqual(model.result, "1/3")
        model.setMode(.atLeast)
        XCTAssertNil(model.result)
        XCTAssertFalse(model.isShowingDecimal)
        model.setProbability("1"); model.calculate()
        XCTAssertEqual(model.result, "1")
        XCTAssertFalse(model.canToggleFormat)
    }
    func testInputsResultAndInvalidation() {
        var model = BinomialModel()
        model.setTrials("10"); model.setSuccesses("3"); model.setProbability("1/2")
        model.calculate()
        XCTAssertEqual(model.result, "15/128")
        model.setMode(.cumulative)
        XCTAssertNil(model.result)
        model.setTrials("4"); model.setSuccesses("2"); model.calculate()
        XCTAssertEqual(model.result, "11/16")
        model.setMode(.atLeast)
        model.calculate()
        XCTAssertEqual(model.result, "11/16")
        model.setMode(.point)
        model.setTrials("10"); model.setSuccesses("3")
        model.setProbability("2")
        XCTAssertNil(model.result)
        model.calculate()
        XCTAssertEqual(model.error, "成功概率必须在 0 至 1 之间")
        model.setProbability("1/2"); model.setSuccesses("11")
        model.calculate()
        XCTAssertNotNil(model.error)
        model.setTrials("31"); model.calculate()
        XCTAssertNotNil(model.error)
    }
}
