import XCTest
import PaperCalcUI

final class StatisticsModelTests: XCTestCase {
    func testInputCalculationAndInvalidation() {
        var model = StatisticsModel()
        model.setInput("1，2\n3")
        model.calculate()
        XCTAssertEqual(model.result?.mean, "2")
        XCTAssertEqual(model.result?.median, "2")
        XCTAssertEqual(model.result?.populationVariance, "2/3")
        XCTAssertEqual(model.result?.sampleVariance, "1")
        model.setInput("1,,3")
        XCTAssertNil(model.result)
        model.calculate()
        XCTAssertNotNil(model.error)
        model.setInput("1/0")
        model.calculate()
        XCTAssertNotNil(model.error)
        model.setInput("5")
        model.calculate()
        XCTAssertNil(model.error)
        XCTAssertNil(model.result?.sampleVariance)
    }
}
