import XCTest
@testable import MathEditorCore

final class ExactComplexTests: XCTestCase {
    func testArithmeticAndFormatting() throws {
        let a = try ExactComplex(real: "1", imaginary: "2")
        let b = try ExactComplex(real: "3", imaginary: "-4")
        XCTAssertEqual(try a.adding(b).formatted, "4 - 2i")
        XCTAssertEqual(try a.multiplied(by: b).formatted, "11 + 2i")
        XCTAssertEqual(try a.divided(by: b).formatted, "-1/5 + 2/5i")
        XCTAssertEqual(try ExactComplex(real: "0", imaginary: "-1").formatted, "-i")
        XCTAssertEqual(try ExactComplex(real: "1/2", imaginary: "0").formatted, "1/2")
        XCTAssertEqual(try a.divided(by: a).formatted, "1")
    }
    func testZeroDivisorAndRange() throws {
        let a = try ExactComplex(real: "1", imaginary: "2")
        let zero = try ExactComplex(real: "0", imaginary: "-0")
        XCTAssertThrowsError(try a.divided(by: zero)) { XCTAssertEqual($0 as? ExactComplex.Failure, .divisionByZero) }
        XCTAssertThrowsError(try ExactComplex(real: "1/0", imaginary: "0"))
        let huge = try ExactComplex(real: "9223372036854775807", imaginary: "0")
        XCTAssertThrowsError(try huge.multiplied(by: huge))
    }
}
