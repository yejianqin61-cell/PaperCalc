import XCTest
@testable import MathEditorCore

final class ExactUnitConversionTests: XCTestCase {
    func testLengthAndTemperatureReferences() throws {
        XCTAssertEqual(try ExactUnitConversion.convert("1/2", from: .kilometre, to: .centimetre), "50000")
        XCTAssertEqual(try ExactUnitConversion.convert("125", from: .centimetre, to: .metre), "5/4")
        XCTAssertEqual(try ExactUnitConversion.convert("0", from: .celsius, to: .fahrenheit), "32")
        XCTAssertEqual(try ExactUnitConversion.convert("100", from: .celsius, to: .fahrenheit), "212")
        XCTAssertEqual(try ExactUnitConversion.convert("-40", from: .fahrenheit, to: .celsius), "-40")
        XCTAssertEqual(try ExactUnitConversion.convert("-273.15", from: .celsius, to: .kelvin), "0")
        XCTAssertEqual(try ExactUnitConversion.convert("0", from: .kelvin, to: .fahrenheit), "-45967/100")
        for input in ["-100", "0", "1/2", "100"] {
            let f = try ExactUnitConversion.convert(input, from: .celsius, to: .fahrenheit)
            XCTAssertEqual(try ExactUnitConversion.convert(f, from: .fahrenheit, to: .celsius), try LinearSystemSolver.normalizedCoefficient(input))
        }
    }
    func testRejectsInvalidUnitsAndImpossibleTemperatures() {
        XCTAssertThrowsError(try ExactUnitConversion.convert("1", from: .metre, to: .celsius)) { XCTAssertEqual($0 as? ExactUnitConversion.Failure, .incompatibleUnits) }
        XCTAssertThrowsError(try ExactUnitConversion.convert("-273.16", from: .celsius, to: .kelvin)) { XCTAssertEqual($0 as? ExactUnitConversion.Failure, .belowAbsoluteZero) }
        XCTAssertThrowsError(try ExactUnitConversion.convert("-1/100", from: .kelvin, to: .kelvin)) { XCTAssertEqual($0 as? ExactUnitConversion.Failure, .belowAbsoluteZero) }
        XCTAssertThrowsError(try ExactUnitConversion.convert("1/0", from: .metre, to: .centimetre))
        XCTAssertThrowsError(try ExactUnitConversion.convert("9223372036854775807", from: .kilometre, to: .metre))
    }
}
