import Foundation
import XCTest
@testable import MathEditorCore

final class PairedStatisticsReferenceTests: XCTestCase {
    private struct Reference: Decodable {
        struct Case: Decodable {
            let x, y: [String]
            let mean_x, mean_y, population_covariance, sample_covariance: String
            let slope, intercept, determination, correlation: String?
            let correlation_is_rational: Bool
        }
        let schema: String
        let cases: [Case]
    }

    func testPairedStatisticsAgainstExactRationalReferences() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/paired-statistics-reference.json"))
        let reference = try JSONDecoder().decode(Reference.self, from: data)
        XCTAssertEqual(reference.schema, "papercalc.paired-statistics-reference/1")
        XCTAssertEqual(reference.cases.count, 48)
        for (index, item) in reference.cases.enumerated() {
            let orders = [Array(item.x.indices), Array(item.x.indices.reversed()), Array(item.x.indices.dropFirst()) + [0]]
            for order in orders {
                let result = try ExactStatistics.summarizePairs(x: order.map { item.x[$0] }, y: order.map { item.y[$0] })
                XCTAssertEqual(result.meanX, item.mean_x, "case \(index)")
                XCTAssertEqual(result.meanY, item.mean_y, "case \(index)")
                XCTAssertEqual(result.populationCovariance, item.population_covariance, "case \(index)")
                XCTAssertEqual(result.sampleCovariance, item.sample_covariance, "case \(index)")
                XCTAssertEqual(result.slope, item.slope, "case \(index)")
                XCTAssertEqual(result.intercept, item.intercept, "case \(index)")
                XCTAssertEqual(result.determination, item.determination, "case \(index)")
                XCTAssertFalse(result.determinationOutOfRange, "case \(index)")
                if item.correlation_is_rational {
                    XCTAssertEqual(result.correlation, item.correlation, "case \(index)")
                    XCTAssertFalse(result.correlationOutOfRange, "case \(index)")
                }
            }
        }
    }
}
