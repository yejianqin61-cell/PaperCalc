import Foundation
import XCTest
@testable import MathEditorCore

final class ExactBinomialTests: XCTestCase {
    func testExpectedValueAndVariance() throws {
        XCTAssertEqual(try ExactBinomial.expectedValue(trials: 10, probability: "1/3"), "10/3")
        XCTAssertEqual(try ExactBinomial.variance(trials: 10, probability: "1/3"), "20/9")
        for p in ["0", "1"] {
            XCTAssertEqual(try ExactBinomial.variance(trials: 30, probability: p), "0")
        }
        XCTAssertEqual(try ExactBinomial.expectedValue(trials: 0, probability: "1/2"), "0")
        XCTAssertThrowsError(try ExactBinomial.variance(trials: 31, probability: "1/2"))
        XCTAssertThrowsError(try ExactBinomial.expectedValue(trials: 2, probability: "3/2"))
    }
    func testIndependentRationalReferenceBank() throws {
        struct Reference: Decodable {
            struct Case: Decodable { let n, k: Int; let p, point, lower, upper: String }
            let schema: String
            let cases: [Case]
        }
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/binomial-reference.json"))
        let reference = try JSONDecoder().decode(Reference.self, from: data)
        XCTAssertEqual(reference.schema, "papercalc.binomial-reference/1")
        XCTAssertEqual(reference.cases.count, 860)
        for item in reference.cases {
            let label = "n=\(item.n), k=\(item.k), p=\(item.p)"
            XCTAssertEqual(try ExactBinomial.probability(trials: item.n, successes: item.k, probability: item.p), item.point, label)
            XCTAssertEqual(try ExactBinomial.cumulativeProbability(trials: item.n, successes: item.k, probability: item.p), item.lower, label)
            XCTAssertEqual(try ExactBinomial.atLeastProbability(trials: item.n, successes: item.k, probability: item.p), item.upper, label)
        }
    }
    func testAtLeastReferencesAndBounds() throws {
        let expected = ["1", "15/16", "11/16", "5/16", "1/16"]
        for k in 0...4 { XCTAssertEqual(try ExactBinomial.atLeastProbability(trials: 4, successes: k, probability: "1/2"), expected[k]) }
        XCTAssertEqual(try ExactBinomial.atLeastProbability(trials: 4, successes: 2, probability: "1/5"), "113/625")
        XCTAssertEqual(try ExactBinomial.atLeastProbability(trials: 4, successes: 1, probability: "0"), "0")
        XCTAssertEqual(try ExactBinomial.atLeastProbability(trials: 4, successes: 4, probability: "1"), "1")
        XCTAssertThrowsError(try ExactBinomial.atLeastProbability(trials: 4, successes: 0, probability: "2")) { XCTAssertEqual($0 as? ExactBinomial.Failure, .invalidProbability) }
    }

    func testCancelledBoundaryPathsStop() async {
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try ExactBinomial.atLeastProbability(trials: 0, successes: 0, probability: "0")
        }
        do { _ = try await task.value; XCTFail("cancelled request returned a value") }
        catch is CancellationError { }
        catch { XCTFail("unexpected error: \(error)") }
    }
    func testCumulativeReferencesAndDegenerateDistributions() throws {
        let expected = ["1/16", "5/16", "11/16", "15/16", "1"]
        for k in 0...4 { XCTAssertEqual(try ExactBinomial.cumulativeProbability(trials: 4, successes: k, probability: "1/2"), expected[k]) }
        XCTAssertEqual(try ExactBinomial.cumulativeProbability(trials: 4, successes: 2, probability: "1/5"), "608/625")
        XCTAssertEqual(try ExactBinomial.cumulativeProbability(trials: 0, successes: 0, probability: "1"), "1")
        XCTAssertEqual(try ExactBinomial.cumulativeProbability(trials: 4, successes: 0, probability: "0"), "1")
        XCTAssertEqual(try ExactBinomial.cumulativeProbability(trials: 4, successes: 3, probability: "1"), "0")
        XCTAssertEqual(try ExactBinomial.cumulativeProbability(trials: 4, successes: 4, probability: "1"), "1")
        XCTAssertThrowsError(try ExactBinomial.cumulativeProbability(trials: 3, successes: 3, probability: "2")) { XCTAssertEqual($0 as? ExactBinomial.Failure, .invalidProbability) }
    }
    func testIndependentProbabilityReferences() throws {
        let expected = ["1/16", "1/4", "3/8", "1/4", "1/16"]
        for k in 0...4 { XCTAssertEqual(try ExactBinomial.probability(trials: 4, successes: k, probability: "1/2"), expected[k]) }
        XCTAssertEqual(try ExactBinomial.probability(trials: 10, successes: 3, probability: ".5"), "15/128")
        XCTAssertEqual(try ExactBinomial.probability(trials: 4, successes: 2, probability: "1/5"), "96/625")
        XCTAssertEqual(try ExactBinomial.probability(trials: 30, successes: 15, probability: "1/2"), "9694845/67108864")
    }
    func testBoundariesAndInvalidInputs() throws {
        XCTAssertEqual(try ExactBinomial.probability(trials: 0, successes: 0, probability: "0"), "1")
        XCTAssertEqual(try ExactBinomial.probability(trials: 5, successes: 0, probability: "0"), "1")
        XCTAssertEqual(try ExactBinomial.probability(trials: 5, successes: 1, probability: "0"), "0")
        XCTAssertEqual(try ExactBinomial.probability(trials: 5, successes: 5, probability: "1"), "1")
        XCTAssertEqual(try ExactBinomial.probability(trials: 5, successes: 4, probability: "1"), "0")
        XCTAssertThrowsError(try ExactBinomial.probability(trials: 31, successes: 0, probability: "1/2")) { XCTAssertEqual($0 as? ExactBinomial.Failure, .invalidTrials) }
        XCTAssertThrowsError(try ExactBinomial.probability(trials: 3, successes: 4, probability: "1/2")) { XCTAssertEqual($0 as? ExactBinomial.Failure, .invalidSuccesses) }
        for p in ["-1/2", "3/2"] {
            XCTAssertThrowsError(try ExactBinomial.probability(trials: 3, successes: 1, probability: p)) { XCTAssertEqual($0 as? ExactBinomial.Failure, .invalidProbability) }
        }
        XCTAssertThrowsError(try ExactBinomial.probability(trials: 3, successes: 1, probability: "1/0"))
    }
}
