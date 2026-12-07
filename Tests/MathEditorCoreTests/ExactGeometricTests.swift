import XCTest
@testable import MathEditorCore

final class ExactGeometricTests: XCTestCase {
    func testExactProbabilitiesAndMoments() throws {
        XCTAssertEqual(try ExactGeometric.probability(trials: 3, probability: "1/3"), "4/27")
        XCTAssertEqual(try ExactGeometric.cumulativeProbability(trials: 3, probability: "1/3"), "19/27")
        XCTAssertEqual(try ExactGeometric.atLeastProbability(trials: 3, probability: "1/3"), "4/9")
        XCTAssertEqual(try ExactGeometric.expectedValue(probability: "1/3"), "3")
        XCTAssertEqual(try ExactGeometric.variance(probability: "1/3"), "6")
        XCTAssertEqual(try ExactGeometric.probability(trials: 4, probability: "1/4"), "27/256")
        XCTAssertEqual(try ExactGeometric.cumulativeProbability(trials: 4, probability: "1/4"), "175/256")
        XCTAssertEqual(try ExactGeometric.atLeastProbability(trials: 4, probability: "1/4"), "27/64")
        XCTAssertEqual(try ExactGeometric.expectedValue(probability: "1/4"), "4")
        XCTAssertEqual(try ExactGeometric.variance(probability: "1/4"), "12")
        for k in 1...8 {
            let point = try ExactGeometric.probability(trials: k, probability: "1/2")
            XCTAssertEqual(point, "1/\(1 << k)")
            XCTAssertEqual(try ExactGeometric.atLeastProbability(trials: k, probability: "1/2"), k == 1 ? "1" : "1/\(1 << (k - 1))")
        }
    }
    func testDegenerateAndInvalidInputs() throws {
        XCTAssertEqual(try ExactGeometric.probability(trials: 1, probability: "1"), "1")
        XCTAssertEqual(try ExactGeometric.probability(trials: 2, probability: "1"), "0")
        XCTAssertEqual(try ExactGeometric.cumulativeProbability(trials: 2, probability: "1"), "1")
        XCTAssertEqual(try ExactGeometric.atLeastProbability(trials: 2, probability: "1"), "0")
        XCTAssertEqual(try ExactGeometric.variance(probability: "1"), "0")
        for p in ["0", "-1/2", "3/2"] {
            XCTAssertThrowsError(try ExactGeometric.probability(trials: 1, probability: p)) { XCTAssertEqual($0 as? ExactGeometric.Failure, .invalidProbability) }
        }
        for k in [0, 31] {
            XCTAssertThrowsError(try ExactGeometric.probability(trials: k, probability: "1/2")) { XCTAssertEqual($0 as? ExactGeometric.Failure, .invalidTrials) }
        }
        XCTAssertThrowsError(try ExactGeometric.probability(trials: 2, probability: "1/0"))
    }
    func testCancellationAtBoundary() async {
        let task = Task { withUnsafeCurrentTask { $0?.cancel() }; return try ExactGeometric.atLeastProbability(trials: 1, probability: "1") }
        do { _ = try await task.value; XCTFail("cancelled request returned a value") }
        catch is CancellationError { }
        catch { XCTFail("unexpected error: \(error)") }
    }
}
