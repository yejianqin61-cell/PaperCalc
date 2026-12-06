import XCTest
import PaperCalcUI

final class BinomialModelTests: XCTestCase {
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
