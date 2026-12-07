import XCTest
import PaperCalcUI

final class StatisticsModelTests: XCTestCase {
    func testRegressionOverflowRetainsCovariance() {
        var model = StatisticsModel()
        model.setMode(.paired)
        model.setInput("-1/2,1/2")
        model.setPairedInput("-5000000000000000000,5000000000000000000")
        model.calculate()
        XCTAssertNil(model.error)
        XCTAssertEqual(model.pairedResult?.populationCovariance, "2500000000000000000")
        XCTAssertEqual(model.pairedResult?.regressionOutOfRange, true)
    }

    func testSampleCovarianceOverflowRetainsRegression() {
        var model = StatisticsModel()
        model.setMode(.paired)
        model.setInput("-2500000000,2500000000")
        model.setPairedInput("-2500000000,2500000000")
        model.calculate()
        XCTAssertNil(model.error)
        XCTAssertEqual(model.pairedResult?.populationCovariance, "6250000000000000000")
        XCTAssertNil(model.pairedResult?.sampleCovariance)
        XCTAssertEqual(model.pairedResult?.slope, "1")
    }

    func testSampleVarianceOverflowRetainsPopulationResult() {
        var model = StatisticsModel()
        model.setInput("0,5000000000")
        model.calculate()
        XCTAssertNil(model.error)
        XCTAssertEqual(model.result?.populationVariance, "6250000000000000000")
        XCTAssertNil(model.result?.sampleVariance)
        XCTAssertEqual(model.result?.count, 2)
    }

    func testLargeOppositeCovarianceContributionsThroughModel() {
        var model = StatisticsModel()
        model.setMode(.paired)
        model.setInput("4,-4,4,-4")
        model.setPairedInput("8000000000000000000,-8000000000000000000,-8000000000000000000,8000000000000000000")
        model.calculate()
        XCTAssertNil(model.error)
        XCTAssertEqual(model.pairedResult?.populationCovariance, "0")
        XCTAssertEqual(model.pairedResult?.slope, "0")
        XCTAssertEqual(model.pairedResult?.correlation, "0")
    }
    func testLargePairedInputProducesRegression() {
        var model = StatisticsModel()
        model.setMode(.paired)
        model.setInput("-4000000000,0,0,0,4000000000")
        model.setPairedInput("4000000000,0,0,0,-4000000000")
        model.calculate()
        XCTAssertNil(model.error)
        XCTAssertEqual(model.pairedResult?.slope, "-1")
        XCTAssertEqual(model.pairedResult?.correlation, "-1")
    }
    func testExactRangeAndResultInvalidation() {
        var model = StatisticsModel()
        model.setInput("-1/2, 1/4, 3/2")
        model.calculate()
        XCTAssertNil(model.error)
        XCTAssertEqual(model.result?.range, "2")
        model.setInput("5")
        XCTAssertNil(model.result)
        model.calculate()
        XCTAssertEqual(model.result?.range, "0")
    }
    func testLargeVarianceThroughSingleVariableInput() {
        var model = StatisticsModel()
        model.setInput("-4000000000,0,0,0,4000000000")
        model.calculate()
        XCTAssertNil(model.error)
        XCTAssertEqual(model.result?.mean, "0")
        XCTAssertEqual(model.result?.populationVariance, "6400000000000000000")
        XCTAssertEqual(model.result?.sampleVariance, "8000000000000000000")
        model.setInput("1,,2")
        XCTAssertNil(model.result)
        model.calculate()
        XCTAssertNil(model.result)
        XCTAssertNotNil(model.error)
    }
    func testZeroCorrelationWithLargePairedValues() {
        var model = StatisticsModel()
        model.setMode(.paired)
        model.setInput("-1,0,1")
        model.setPairedInput("6000000000,0,6000000000")
        model.calculate()
        XCTAssertNil(model.error)
        XCTAssertEqual(model.pairedResult?.determination, "0")
        XCTAssertEqual(model.pairedResult?.correlation, "0")
        XCTAssertEqual(model.pairedResult?.correlationOutOfRange, false)
        model.setPairedInput("1,2")
        XCTAssertNil(model.pairedResult)
        model.calculate()
        XCTAssertEqual(model.error, "两列数据数量必须相同")
    }
    func testPastedBoundaryWhitespaceAndMissingEntries() {
        var model = StatisticsModel()
        model.setInput(" \r\n1\r\n2\r\n3\n ")
        model.calculate()
        XCTAssertEqual(model.result?.mean, "2")
        model.setMode(.paired)
        model.setPairedInput("\n3\n5\n7\r\n")
        model.calculate()
        XCTAssertEqual(model.pairedResult?.slope, "2")
        for invalid in ["", " \n ", "1,,2", "1\n\n2", ",1", "1,"] {
            model.setInput(invalid)
            model.calculate()
            XCTAssertNil(model.pairedResult)
            XCTAssertNotNil(model.error, invalid)
        }
    }
    func testPairedInputAndSwitching() {
        var model = StatisticsModel()
        model.setMode(.paired)
        model.setInput("1,2,3")
        model.setPairedInput("3,5,7")
        model.calculate()
        XCTAssertEqual(model.pairedResult?.slope, "2")
        XCTAssertEqual(model.pairedResult?.intercept, "1")
        XCTAssertEqual(model.pairedResult?.determination, "1")
        XCTAssertEqual(model.pairedResult?.correlation, "1")
        model.setPairedInput("1,2")
        XCTAssertNil(model.pairedResult)
        model.calculate()
        XCTAssertEqual(model.error, "两列数据数量必须相同")
        model.setMode(.single)
        model.calculate()
        XCTAssertEqual(model.result?.mean, "2")
        XCTAssertNil(model.pairedResult)
    }
    func testInputCalculationAndInvalidation() {
        var model = StatisticsModel()
        model.setInput("1，2\n3")
        model.calculate()
        XCTAssertEqual(model.result?.mean, "2")
        XCTAssertEqual(model.result?.median, "2")
        XCTAssertEqual(model.result?.populationVariance, "2/3")
        XCTAssertEqual(model.result?.sampleVariance, "1")
        XCTAssertEqual(model.result?.sampleStandardDeviation, "1")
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
