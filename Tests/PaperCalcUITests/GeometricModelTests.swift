import XCTest
import PaperCalcUI

final class GeometricModelTests: XCTestCase {
    func testMomentsRemainWhenProbabilityExceedsExactRange() {
        var model = GeometricModel()
        model.setTrials("30"); model.setProbability("1/10"); model.calculate()
        XCTAssertNil(model.result)
        XCTAssertEqual(model.error, "计算超出支持范围")
        XCTAssertEqual(model.expectedValue, "10")
        XCTAssertEqual(model.variance, "90")
    }
    func testModesMomentsAndInvalidation() {
        var model = GeometricModel()
        model.setTrials("3"); model.setProbability("1/3"); model.calculate()
        XCTAssertEqual(model.result, "4/27")
        XCTAssertEqual(model.expectedValue, "3")
        XCTAssertEqual(model.variance, "6")
        model.setMode(.cumulative); XCTAssertNil(model.result); model.calculate(); XCTAssertEqual(model.result, "19/27")
        model.setMode(.atLeast); model.calculate(); XCTAssertEqual(model.result, "4/9")
        model.setProbability("0"); model.calculate(); XCTAssertEqual(model.error, "成功概率必须大于 0 且不超过 1")
        model.setProbability("1/2"); model.setTrials("0"); model.calculate(); XCTAssertNotNil(model.error)
    }
    func testDecimalFormattingAndRecovery() {
        var model = GeometricModel()
        model.setTrials("1"); model.setProbability("1/3"); model.calculate()
        XCTAssertEqual(model.result, "1/3")
        XCTAssertTrue(model.canToggleFormat)
        model.toggleFormat(); XCTAssertEqual(model.result, "≈0.3333333333")
        model.setDisplayPrecision(20); XCTAssertEqual(model.result, "≈0.33333333333333333333")
        model.toggleFormat(); XCTAssertEqual(model.result, "1/3")
        model.setProbability("1"); model.calculate(); XCTAssertEqual(model.result, "1"); XCTAssertNil(model.error)
    }
}
