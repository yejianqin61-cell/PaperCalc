import XCTest
@testable import MathEditorCore

final class ApproximateLiteralTests: XCTestCase {
    func testFiniteDecimalAndScientificNotation() throws {
        let value = try XCTUnwrap(ApproximateLiteral("-1.234E-5"))
        XCTAssertTrue(value.negative)
        XCTAssertEqual(value.mantissa, "1.234")
        XCTAssertEqual(value.exponent, -5)
        XCTAssertNotNil(ApproximateLiteral("1e+1000"))
        XCTAssertNotNil(ApproximateLiteral("0.0"))
    }

    func testRejectsInvalidOrUnboundedValues() {
        for value in ["", "NaN", "inf", ".", "1.2.3", "1e", "1e1001", "1e-1001", "+2", String(repeating: "1", count: 129)] {
            XCTAssertNil(ApproximateLiteral(value), value)
        }
    }
}
