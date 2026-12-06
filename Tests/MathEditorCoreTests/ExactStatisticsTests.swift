import XCTest
@testable import MathEditorCore

final class ExactStatisticsTests: XCTestCase {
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
        XCTAssertEqual(result.populationVariance, "2/3")
        XCTAssertEqual(result.sampleVariance, "1")
        let fractions = try ExactStatistics.summarize(["1/2", "1.5"])
        XCTAssertEqual(fractions.mean, "1")
        XCTAssertEqual(fractions.populationVariance, "1/4")
        XCTAssertEqual(fractions.sampleVariance, "1/2")
        let singleton = try ExactStatistics.summarize(["-7/3"])
        XCTAssertEqual(singleton.mean, "-7/3")
        XCTAssertEqual(singleton.populationVariance, "0")
        XCTAssertNil(singleton.sampleVariance)
    }
    func testBoundsAndInvalidInput() throws {
        XCTAssertThrowsError(try ExactStatistics.summarize([])) { XCTAssertEqual($0 as? ExactStatistics.Failure, .invalidCount) }
        XCTAssertThrowsError(try ExactStatistics.summarize(Array(repeating: "1", count: 101))) { XCTAssertEqual($0 as? ExactStatistics.Failure, .invalidCount) }
        XCTAssertEqual(try ExactStatistics.summarize(Array(repeating: "2", count: 100)).populationVariance, "0")
        XCTAssertThrowsError(try ExactStatistics.summarize(["1", "1/0"]))
        XCTAssertThrowsError(try ExactStatistics.summarize(["9223372036854775807", "9223372036854775807"]))
    }
}
