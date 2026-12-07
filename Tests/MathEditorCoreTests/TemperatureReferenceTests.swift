import XCTest
@testable import MathEditorCore

final class TemperatureReferenceTests: XCTestCase {
    func testAbsoluteTemperatureConversionsAgainstRationalReference() throws {
        // Values generated independently with Python Fraction from absolute-zero offsets.
        let cases: [(String, ExactUnitConversion.Unit, ExactUnitConversion.Unit, String)] = [
            ("-273.15", .celsius, .celsius, "-5463/20"),
            ("-273.15", .celsius, .fahrenheit, "-45967/100"),
            ("-273.15", .celsius, .kelvin, "0"),
            ("-40", .celsius, .celsius, "-40"),
            ("-40", .celsius, .fahrenheit, "-40"),
            ("-40", .celsius, .kelvin, "4663/20"),
            ("0", .celsius, .celsius, "0"),
            ("0", .celsius, .fahrenheit, "32"),
            ("0", .celsius, .kelvin, "5463/20"),
            ("37", .celsius, .celsius, "37"),
            ("37", .celsius, .fahrenheit, "493/5"),
            ("37", .celsius, .kelvin, "6203/20"),
            ("100", .celsius, .celsius, "100"),
            ("100", .celsius, .fahrenheit, "212"),
            ("100", .celsius, .kelvin, "7463/20"),
            ("-459.67", .fahrenheit, .celsius, "-5463/20"),
            ("-459.67", .fahrenheit, .fahrenheit, "-45967/100"),
            ("-459.67", .fahrenheit, .kelvin, "0"),
            ("-40", .fahrenheit, .celsius, "-40"),
            ("-40", .fahrenheit, .fahrenheit, "-40"),
            ("-40", .fahrenheit, .kelvin, "4663/20"),
            ("0", .fahrenheit, .celsius, "-160/9"),
            ("0", .fahrenheit, .fahrenheit, "0"),
            ("0", .fahrenheit, .kelvin, "45967/180"),
            ("32", .fahrenheit, .celsius, "0"),
            ("32", .fahrenheit, .fahrenheit, "32"),
            ("32", .fahrenheit, .kelvin, "5463/20"),
            ("212", .fahrenheit, .celsius, "100"),
            ("212", .fahrenheit, .fahrenheit, "212"),
            ("212", .fahrenheit, .kelvin, "7463/20"),
            ("0", .kelvin, .celsius, "-5463/20"),
            ("0", .kelvin, .fahrenheit, "-45967/100"),
            ("0", .kelvin, .kelvin, "0"),
            ("233.15", .kelvin, .celsius, "-40"),
            ("233.15", .kelvin, .fahrenheit, "-40"),
            ("233.15", .kelvin, .kelvin, "4663/20"),
            ("273.15", .kelvin, .celsius, "0"),
            ("273.15", .kelvin, .fahrenheit, "32"),
            ("273.15", .kelvin, .kelvin, "5463/20"),
            ("310.15", .kelvin, .celsius, "37"),
            ("310.15", .kelvin, .fahrenheit, "493/5"),
            ("310.15", .kelvin, .kelvin, "6203/20"),
            ("373.15", .kelvin, .celsius, "100"),
            ("373.15", .kelvin, .fahrenheit, "212"),
            ("373.15", .kelvin, .kelvin, "7463/20"),
        ]
        for (input, source, destination, expected) in cases {
            XCTAssertEqual(try ExactUnitConversion.convert(input, from: source, to: destination), expected,
                           "\(input) \(source) → \(destination)")
        }
    }
}
