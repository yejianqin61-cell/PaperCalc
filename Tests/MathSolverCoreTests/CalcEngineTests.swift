import XCTest
@testable import MathSolverCore

final class CalcEngineTests: XCTestCase {
    func testPowerMatchesFortyDigitSquareRootOfTwoReference() throws {
        let result = try CalcEngine.power(base: "2", exponent: "0.5", precision: 40)
        XCTAssertEqual(result, "1.414213562373095048801688724209698078570")
    }

    func testZeroPrecisionIsRejected() {
        XCTAssertThrowsError(try CalcEngine.power(base: "2", exponent: "0.5", precision: 0))
    }

    func testInvalidDecimalIsRejected() {
        XCTAssertThrowsError(try CalcEngine.power(base: "two", exponent: "0.5", precision: 40))
    }
}
