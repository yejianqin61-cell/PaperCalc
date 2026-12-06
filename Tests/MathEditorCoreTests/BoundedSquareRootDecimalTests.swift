import XCTest
@testable import MathEditorCore

final class BoundedSquareRootDecimalTests: XCTestCase {
    func testIndependentHighPrecisionValues() {
        let examples: [(Int, Int, String)] = [
            (2, 1, "1.4142135623730950488016887242096980785696"),
            (1, 2, "0.7071067811865475244008443621048490392848"),
            (2, 3, "0.8164965809277260327324280249019637973219"),
            (1000, 1, "31.6227766016837933199889354443271853371955"),
            (1, 1000, "0.0316227766016837933199889354443271853371"),
            (4, 9, "0.6666666666666666666666666666666666666666")
        ]
        for (p, q, expected) in examples {
            XCTAssertEqual(BoundedSquareRootDecimal.digits(numerator: p, denominator: q), expected)
        }
    }
    func testRejectsOutOfRange() {
        for (p, q) in [(0, 1), (1, 0), (-1, 2), (1001, 1), (2, 501)] {
            XCTAssertNil(BoundedSquareRootDecimal.digits(numerator: p, denominator: q))
        }
    }
}
