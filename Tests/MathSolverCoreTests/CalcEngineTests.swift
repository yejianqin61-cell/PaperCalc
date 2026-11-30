import XCTest
@testable import MathSolverCore

final class CalcEngineTests: XCTestCase {
    func testPowerMatchesFortyDigitSquareRootOfTwoReference() throws {
        let result = try CalcEngine.power(base: "2", exponent: "0.5", precision: 40)
        XCTAssertTrue(result.hasPrefix("1.41421356237309504880168872420969807857"))
    }

    func testZeroPrecisionIsRejected() {
        XCTAssertThrowsError(try CalcEngine.power(base: "2", exponent: "0.5", precision: 0))
    }

    func testInvalidDecimalIsRejected() {
        XCTAssertThrowsError(try CalcEngine.power(base: "two", exponent: "0.5", precision: 40))
    }
}
