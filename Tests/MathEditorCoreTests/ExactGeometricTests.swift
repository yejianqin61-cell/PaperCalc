import Foundation
import XCTest
@testable import MathEditorCore

final class ExactGeometricTests: XCTestCase {
    private struct Reference: Decodable {
        struct Case: Decodable { let probability, point, cumulative, at_least, mean, variance: String; let trials: Int }
        let schema: String
        let cases: [Case]
    }
    func testAgainstIndependentExactReferences() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/geometric-reference.json"))
        let reference = try JSONDecoder().decode(Reference.self, from: data)
        XCTAssertEqual(reference.schema, "papercalc.geometric-reference/1")
        XCTAssertEqual(reference.cases.count, 36)
        for (index, item) in reference.cases.enumerated() {
            XCTAssertEqual(try ExactGeometric.probability(trials: item.trials, probability: item.probability), item.point, "case \(index)")
            XCTAssertEqual(try ExactGeometric.cumulativeProbability(trials: item.trials, probability: item.probability), item.cumulative, "case \(index)")
            XCTAssertEqual(try ExactGeometric.atLeastProbability(trials: item.trials, probability: item.probability), item.at_least, "case \(index)")
            XCTAssertEqual(try ExactGeometric.expectedValue(probability: item.probability), item.mean, "case \(index)")
            XCTAssertEqual(try ExactGeometric.variance(probability: item.probability), item.variance, "case \(index)")
        }
    }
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
