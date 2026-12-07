import XCTest
@testable import MathEditorCore

final class ExactStatisticsTests: XCTestCase {
    func testPopulationStatisticsSurviveSampleVarianceOverflow() throws {
        let result = try ExactStatistics.summarize(["0", "5000000000"])
        XCTAssertEqual(result.count, 2)
        XCTAssertEqual(result.mean, "2500000000")
        XCTAssertEqual(result.median, "2500000000")
        XCTAssertEqual(result.populationVariance, "6250000000000000000")
        XCTAssertNil(result.sampleVariance)
        XCTAssertNil(result.sampleStandardDeviation)
    }

    func testCovarianceSurvivesRegressionSlopeOverflow() throws {
        let x = ["-1/2", "1/2"]
        for (y, sign) in [(["-5000000000000000000", "5000000000000000000"], ""),
                          (["5000000000000000000", "-5000000000000000000"], "-")] {
            let result = try ExactStatistics.summarizePairs(x: x, y: y)
            XCTAssertEqual(result.populationCovariance, sign + "2500000000000000000")
            XCTAssertEqual(result.sampleCovariance, sign + "5000000000000000000")
            XCTAssertNil(result.slope)
            XCTAssertNil(result.intercept)
            XCTAssertTrue(result.regressionOutOfRange)
        }
        let constant = try ExactStatistics.summarizePairs(x: ["1", "1"], y: ["1", "2"])
        XCTAssertFalse(constant.regressionOutOfRange)
    }
    func testCovarianceSurvivesRegressionInterceptOverflow() throws {
        let result = try ExactStatistics.summarizePairs(x: ["1", "2"], y: ["-9000000000000000000", "0"])
        XCTAssertEqual(result.populationCovariance, "2250000000000000000")
        XCTAssertEqual(result.slope, "9000000000000000000")
        XCTAssertNil(result.intercept)
        XCTAssertTrue(result.regressionOutOfRange)
    }
    func testPopulationAndRegressionSurviveSampleCovarianceOverflow() throws {
        let x = ["-2500000000", "2500000000"]
        for (y, sign) in [(x, ""), (Array(x.reversed()), "-")] {
            let result = try ExactStatistics.summarizePairs(x: x, y: y)
            XCTAssertEqual(result.populationCovariance, sign + "6250000000000000000")
            XCTAssertNil(result.sampleCovariance)
            XCTAssertEqual(result.slope, sign + "1")
            XCTAssertEqual(result.intercept, "0")
            XCTAssertEqual(result.correlation, sign + "1")
        }
    }
    func testCovarianceCancelsLargeOppositeContributions() throws {
        let large = "8000000000000000000"
        for (x, y) in [(["4", "-4", "4", "-4"], [large, "-" + large, "-" + large, large]),
                       (["4", "-4", "4", "-4"], ["-" + large, large, large, "-" + large])] {
            let result = try ExactStatistics.summarizePairs(x: x, y: y)
            XCTAssertEqual(result.populationCovariance, "0")
            XCTAssertEqual(result.sampleCovariance, "0")
            XCTAssertEqual(result.slope, "0")
            XCTAssertEqual(result.intercept, "0")
            XCTAssertEqual(result.determination, "0")
            XCTAssertEqual(result.correlation, "0")
        }
    }
    func testLargeYVarianceCanStillYieldExactCorrelation() throws {
        let x = ["-1", "0", "0", "0", "1"]
        let y = ["-4000000000", "0", "0", "0", "4000000000"]
        let result = try ExactStatistics.summarizePairs(x: x, y: y)
        XCTAssertEqual(result.populationCovariance, "1600000000")
        XCTAssertEqual(result.sampleCovariance, "2000000000")
        XCTAssertEqual(result.slope, "4000000000")
        XCTAssertEqual(result.intercept, "0")
        XCTAssertEqual(result.determination, "1")
        XCTAssertEqual(result.correlation, "1")
        XCTAssertFalse(result.determinationOutOfRange)
        XCTAssertFalse(result.correlationOutOfRange)
    }
    func testLargePairedValuesUseBoundedNormalizedSums() throws {
        let x = ["-4000000000", "0", "0", "0", "4000000000"]
        for (y, sign) in [(x, "1"), (x.reversed().map { $0 }, "-1")] {
            let result = try ExactStatistics.summarizePairs(x: x, y: y)
            XCTAssertEqual(result.populationCovariance, sign == "1" ? "6400000000000000000" : "-6400000000000000000")
            XCTAssertEqual(result.sampleCovariance, sign == "1" ? "8000000000000000000" : "-8000000000000000000")
            XCTAssertEqual(result.slope, sign)
            XCTAssertEqual(result.intercept, "0")
            XCTAssertEqual(result.determination, "1")
            XCTAssertEqual(result.correlation, sign)
        }
    }
    func testVarianceAvoidsOverflowingSquaredDeviationSum() throws {
        let result = try ExactStatistics.summarize(["-2400000000", "0", "2400000000"])
        XCTAssertEqual(result.mean, "0")
        XCTAssertEqual(result.populationVariance, "3840000000000000000")
        XCTAssertEqual(result.sampleVariance, "5760000000000000000")
        XCTAssertEqual(result.sampleStandardDeviation, "2400000000")
        XCTAssertEqual(result.median, "0")
        let large = try ExactStatistics.summarize(["-4000000000", "0", "0", "0", "4000000000"])
        XCTAssertEqual(large.mean, "0")
        XCTAssertEqual(large.populationVariance, "6400000000000000000")
        XCTAssertEqual(large.sampleVariance, "8000000000000000000")
        XCTAssertEqual(large.median, "0")
    }
    func testMeanAvoidsOrderDependentIntermediateOverflow() throws {
        let large = "8000000000000000000"
        for x in [[large, large, "-" + large, "-" + large], ["-" + large, "-" + large, large, large]] {
            let result = try ExactStatistics.summarizePairs(x: x, y: ["7", "7", "7", "7"])
            XCTAssertEqual(result.meanX, "0")
            XCTAssertEqual(result.populationCovariance, "0")
            XCTAssertEqual(result.slope, "0")
            XCTAssertEqual(result.intercept, "7")
        }
        let max = "9223372036854775807"
        for first in 0..<4 {
            for second in (first + 1)..<4 {
                let x = (0..<4).map { $0 == first || $0 == second ? max : "-" + max }
                let result = try ExactStatistics.summarizePairs(x: x, y: ["7", "7", "7", "7"])
                XCTAssertEqual(result.meanX, "0", "\(x)")
                XCTAssertEqual(result.slope, "0", "\(x)")
                XCTAssertEqual(result.intercept, "7", "\(x)")
            }
        }
    }
    func testConstantXWithOverflowingYDeviation() throws {
        let maximum = "9223372036854775807"
        let result = try ExactStatistics.summarizePairs(x: ["2", "2", "2"], y: ["-" + maximum, maximum, maximum])
        XCTAssertEqual(result.meanX, "2")
        XCTAssertEqual(result.meanY, maximum + "/3")
        XCTAssertEqual(result.populationCovariance, "0")
        XCTAssertEqual(result.sampleCovariance, "0")
        XCTAssertNil(result.slope)
        XCTAssertNil(result.intercept)
        XCTAssertNil(result.determination)
        XCTAssertNil(result.correlation)
        XCTAssertFalse(result.determinationOutOfRange)
        XCTAssertFalse(result.correlationOutOfRange)
    }
    func testConstantYWithOverflowingXVariance() throws {
        let result = try ExactStatistics.summarizePairs(x: ["-4000000000", "0", "4000000000"], y: ["7", "7", "7"])
        XCTAssertEqual(result.meanX, "0")
        XCTAssertEqual(result.populationCovariance, "0")
        XCTAssertEqual(result.sampleCovariance, "0")
        XCTAssertEqual(result.slope, "0")
        XCTAssertEqual(result.intercept, "7")
        XCTAssertNil(result.determination)
        XCTAssertNil(result.correlation)
        XCTAssertFalse(result.determinationOutOfRange)
        XCTAssertFalse(result.correlationOutOfRange)
        let singleton = try ExactStatistics.summarizePairs(x: ["1"], y: ["7"])
        XCTAssertNil(singleton.sampleCovariance)
        XCTAssertNil(singleton.slope)
        XCTAssertNil(singleton.intercept)
    }
    func testZeroCorrelationWhenYVarianceOverflows() throws {
        let result = try ExactStatistics.summarizePairs(x: ["-1", "0", "1"], y: ["6000000000", "0", "6000000000"])
        XCTAssertEqual(result.populationCovariance, "0")
        XCTAssertEqual(result.slope, "0")
        XCTAssertEqual(result.intercept, "4000000000")
        XCTAssertEqual(result.determination, "0")
        XCTAssertEqual(result.correlation, "0")
        XCTAssertFalse(result.determinationOutOfRange)
        XCTAssertFalse(result.correlationOutOfRange)
    }
    func testPairedCovarianceAndRegression() throws {
        let positive = try ExactStatistics.summarizePairs(x: ["1", "2", "3"], y: ["3", "5", "7"])
        XCTAssertEqual(positive.meanX, "2")
        XCTAssertEqual(positive.meanY, "5")
        XCTAssertEqual(positive.populationCovariance, "4/3")
        XCTAssertEqual(positive.sampleCovariance, "2")
        XCTAssertEqual(positive.slope, "2")
        XCTAssertEqual(positive.intercept, "1")
        XCTAssertEqual(positive.determination, "1")
        XCTAssertEqual(positive.correlation, "1")
        let negative = try ExactStatistics.summarizePairs(x: ["0", "1/2", "1"], y: ["1", "0", "-1"])
        XCTAssertEqual(negative.slope, "-2")
        XCTAssertEqual(negative.intercept, "1")
        XCTAssertEqual(negative.determination, "1")
        XCTAssertEqual(negative.correlation, "-1")
        let partial = try ExactStatistics.summarizePairs(x: ["-1", "0", "1"], y: ["1", "0", "0"])
        XCTAssertEqual(partial.determination, "3/4")
        XCTAssertEqual(partial.correlation, "-1/2*sqrt(3)")
        let uncorrelated = try ExactStatistics.summarizePairs(x: ["-1", "0", "1"], y: ["1", "-2", "1"])
        XCTAssertEqual(uncorrelated.determination, "0")
        XCTAssertEqual(uncorrelated.correlation, "0")
        let unsupportedRoot = try ExactStatistics.summarizePairs(x: ["0", "1", "2", "3"], y: ["-3", "-3", "-2", "-1"])
        XCTAssertEqual(unsupportedRoot.determination, "49/55")
        XCTAssertNil(unsupportedRoot.correlation)
        XCTAssertTrue(unsupportedRoot.correlationOutOfRange)
        XCTAssertNotNil(unsupportedRoot.slope)
        let constant = try ExactStatistics.summarizePairs(x: ["2", "2"], y: ["1", "3"])
        XCTAssertEqual(constant.populationCovariance, "0")
        XCTAssertNil(constant.slope)
        XCTAssertNil(constant.intercept)
        XCTAssertNil(constant.determination)
        XCTAssertNil(constant.correlation)
        XCTAssertFalse(constant.correlationOutOfRange)
        let constantY = try ExactStatistics.summarizePairs(x: ["1", "2"], y: ["3", "3"])
        XCTAssertEqual(constantY.slope, "0")
        XCTAssertNil(constantY.determination)
        XCTAssertNil(constantY.correlation)
        let max = "9223372036854775807"
        let largeX = try ExactStatistics.summarizePairs(x: [max, max], y: ["1", "3"])
        XCTAssertEqual(largeX.meanX, max)
        XCTAssertEqual(largeX.meanY, "2")
        XCTAssertEqual(largeX.populationCovariance, "0")
        XCTAssertNil(largeX.slope)
        XCTAssertNil(largeX.correlation)
        let largeConstantY = try ExactStatistics.summarizePairs(x: ["1", "2"], y: [max, max])
        XCTAssertEqual(largeConstantY.meanY, max)
        XCTAssertEqual(largeConstantY.slope, "0")
        XCTAssertEqual(largeConstantY.intercept, max)
        XCTAssertNil(largeConstantY.correlation)
        let largeY = try ExactStatistics.summarizePairs(x: ["0", "1"], y: ["3000000000", "-3000000000"])
        XCTAssertEqual(largeY.slope, "-6000000000")
        XCTAssertEqual(largeY.intercept, "3000000000")
        XCTAssertEqual(largeY.determination, "1")
        XCTAssertEqual(largeY.correlation, "-1")
        XCTAssertFalse(largeY.determinationOutOfRange)
        XCTAssertFalse(largeY.correlationOutOfRange)
        let tooLargeY = try ExactStatistics.summarizePairs(x: ["0", "1"], y: ["6000000000", "-6000000000"])
        XCTAssertEqual(tooLargeY.slope, "-12000000000")
        XCTAssertEqual(tooLargeY.intercept, "6000000000")
        XCTAssertNil(tooLargeY.determination)
        XCTAssertTrue(tooLargeY.determinationOutOfRange)
        XCTAssertTrue(tooLargeY.correlationOutOfRange)
        let singleton = try ExactStatistics.summarizePairs(x: ["1"], y: ["2"])
        XCTAssertNil(singleton.sampleCovariance)
        XCTAssertNil(singleton.slope)
        XCTAssertThrowsError(try ExactStatistics.summarizePairs(x: ["1"], y: [])) { XCTAssertEqual($0 as? ExactStatistics.Failure, .mismatchedCount) }
        XCTAssertThrowsError(try ExactStatistics.summarizePairs(x: [], y: [])) { XCTAssertEqual($0 as? ExactStatistics.Failure, .invalidCount) }
        XCTAssertThrowsError(try ExactStatistics.summarizePairs(x: ["1/0"], y: ["2"]))
    }
    func testCancelledStatisticsStops() async {
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try ExactStatistics.summarize(Array(repeating: "1", count: 100))
        }
        do { _ = try await task.value; XCTFail("cancelled calculation returned a result") }
        catch is CancellationError { }
        catch { XCTFail("unexpected error: \(error)") }
    }
    func testExactMeanAndVariances() throws {
        let result = try ExactStatistics.summarize(["1", "2", "3"])
        XCTAssertEqual(result.count, 3)
        XCTAssertEqual(result.mean, "2")
        XCTAssertEqual(result.minimum, "1")
        XCTAssertEqual(result.median, "2")
        XCTAssertEqual(result.maximum, "3")
        XCTAssertEqual(result.populationVariance, "2/3")
        XCTAssertEqual(result.sampleVariance, "1")
        XCTAssertEqual(result.populationStandardDeviation, "1/3*sqrt(6)")
        XCTAssertEqual(result.sampleStandardDeviation, "1")
        let fractions = try ExactStatistics.summarize(["1/2", "1.5"])
        XCTAssertEqual(fractions.mean, "1")
        XCTAssertEqual(fractions.median, "1")
        XCTAssertEqual(fractions.populationVariance, "1/4")
        XCTAssertEqual(fractions.sampleVariance, "1/2")
        XCTAssertEqual(fractions.populationStandardDeviation, "1/2")
        XCTAssertEqual(fractions.sampleStandardDeviation, "1/2*sqrt(2)")
        let singleton = try ExactStatistics.summarize(["-7/3"])
        XCTAssertEqual(singleton.mean, "-7/3")
        XCTAssertEqual(singleton.populationVariance, "0")
        XCTAssertNil(singleton.sampleVariance)
        XCTAssertEqual(singleton.populationStandardDeviation, "0")
        XCTAssertNil(singleton.sampleStandardDeviation)
        XCTAssertEqual(singleton.minimum, "-7/3")
        XCTAssertEqual(singleton.median, "-7/3")
        XCTAssertEqual(singleton.maximum, "-7/3")
    }
    func testNearbyLargeValuesAvoidIntermediateSumOverflow() throws {
        let result = try ExactStatistics.summarize(["9223372036854775807", "9223372036854775805"])
        XCTAssertEqual(result.mean, "9223372036854775806")
        XCTAssertEqual(result.median, result.mean)
        XCTAssertEqual(result.populationVariance, "1")
        XCTAssertEqual(result.sampleVariance, "2")
        let negative = try ExactStatistics.summarize(["-9223372036854775807", "-9223372036854775805"])
        XCTAssertEqual(negative.mean, "-9223372036854775806")
        XCTAssertEqual(negative.median, negative.mean)
        XCTAssertEqual(negative.populationVariance, "1")
        let paired = try ExactStatistics.summarizePairs(x: ["9223372036854775805", "9223372036854775807"], y: ["1", "3"])
        XCTAssertEqual(paired.meanX, "9223372036854775806")
        XCTAssertEqual(paired.populationCovariance, "1")
        XCTAssertEqual(paired.slope, "1")
        XCTAssertEqual(paired.intercept, "-9223372036854775804")
        XCTAssertEqual(paired.correlation, "1")
    }
    func testUnsupportedStandardDeviationPreservesVariance() throws {
        let result = try ExactStatistics.summarize(["0", "1", "100"])
        XCTAssertEqual(result.populationVariance, "19802/9")
        XCTAssertNil(result.populationStandardDeviation)
        XCTAssertEqual(result.mean, "101/3")
    }
    func testExactOrderingWithMixedSignsAndRepeatedValues() throws {
        let result = try ExactStatistics.summarize(["1/2", "-1/3", "-1/2", "2/3", "1/2"])
        XCTAssertEqual(result.minimum, "-1/2")
        XCTAssertEqual(result.median, "1/2")
        XCTAssertEqual(result.maximum, "2/3")
        let even = try ExactStatistics.summarize(["-3", "1/2", "-1", "2"])
        XCTAssertEqual(even.median, "-1/4")
    }
    func testBoundsAndInvalidInput() throws {
        XCTAssertThrowsError(try ExactStatistics.summarize([])) { XCTAssertEqual($0 as? ExactStatistics.Failure, .invalidCount) }
        XCTAssertThrowsError(try ExactStatistics.summarize(Array(repeating: "1", count: 101))) { XCTAssertEqual($0 as? ExactStatistics.Failure, .invalidCount) }
        XCTAssertEqual(try ExactStatistics.summarize(Array(repeating: "2", count: 100)).populationVariance, "0")
        XCTAssertThrowsError(try ExactStatistics.summarize(["1", "1/0"]))
        let large = try ExactStatistics.summarize(["9223372036854775807", "+9223372036854775807"])
        XCTAssertEqual(large.mean, "9223372036854775807")
        XCTAssertEqual(large.median, large.mean)
        XCTAssertEqual(large.minimum, large.mean)
        XCTAssertEqual(large.maximum, large.mean)
        XCTAssertEqual(large.populationVariance, "0")
        XCTAssertEqual(large.sampleVariance, "0")
        XCTAssertEqual(large.populationStandardDeviation, "0")
        XCTAssertEqual(large.sampleStandardDeviation, "0")
        XCTAssertThrowsError(try ExactStatistics.summarize(["9223372036854775807", "9223372036854775806"]))
    }
}
