import XCTest
@testable import MathEditorCore

final class ExactMatrixTests: XCTestCase {
    func testRectangularMultiplicationAndExactAddition() throws {
        let a = try ExactMatrix(rows: [["1/2", "2", "-1"], [".25", "0", "3"]])
        let b = try ExactMatrix(rows: [["2", "1"], ["-1", "1/2"], ["3", "0"]])
        XCTAssertEqual(try a.multiplied(by: b).rows, [["-4", "3/2"], ["19/2", "1/4"]])
        XCTAssertEqual(try a.adding(a).rows, [["1", "4", "-2"], ["1/2", "0", "6"]])
        XCTAssertEqual(try a.transposed().rows, [["1/2", "1/4"], ["2", "0"], ["-1", "3"]])
        XCTAssertEqual(try a.transposed().transposed(), a)
    }

    func testSixBySixIdentityAndDimensionFailures() throws {
        let rows = (0..<6).map { i in (0..<6).map { j in String(i * 6 + j - 10) } }
        let identity = (0..<6).map { i in (0..<6).map { j in i == j ? "1" : "0" } }
        let a = try ExactMatrix(rows: rows)
        let unit = try ExactMatrix(rows: identity)
        XCTAssertEqual(try a.multiplied(by: unit), a)
        XCTAssertEqual(try unit.multiplied(by: a), a)
        let column = try ExactMatrix(rows: [["1"], ["2"]])
        XCTAssertThrowsError(try a.adding(column)) { XCTAssertEqual($0 as? ExactMatrix.Failure, .incompatibleDimensions) }
        XCTAssertThrowsError(try a.multiplied(by: column)) { XCTAssertEqual($0 as? ExactMatrix.Failure, .incompatibleDimensions) }
        for invalid: [[String]] in [[], [[]], [["1"], ["1", "2"]], Array(repeating: ["0"], count: 7), [Array(repeating: "0", count: 7)]] {
            XCTAssertThrowsError(try ExactMatrix(rows: invalid)) { XCTAssertEqual($0 as? ExactMatrix.Failure, .invalidDimensions) }
        }
        XCTAssertThrowsError(try ExactMatrix(rows: [["1/0"]]))
        XCTAssertThrowsError(try ExactMatrix(rows: [["x"]]))
    }

    func testOverflowDoesNotReturnAnApproximation() throws {
        let a = try ExactMatrix(rows: [["9223372036854775807"]])
        XCTAssertThrowsError(try a.adding(a))
        XCTAssertThrowsError(try a.multiplied(by: a))
        XCTAssertEqual(a.rows, [["9223372036854775807"]])
    }
}
