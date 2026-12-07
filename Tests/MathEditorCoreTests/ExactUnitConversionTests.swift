import XCTest
@testable import MathEditorCore

final class ExactUnitConversionTests: XCTestCase {
    func testPressureReferencesAndDimensionChecks() throws {
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .standardAtmosphere, to: .pascal), "101325")
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .standardAtmosphere, to: .torr), "760")
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .bar, to: .kilopascal), "100")
        XCTAssertEqual(try ExactUnitConversion.convert("-2", from: .megapascal, to: .bar), "-20")
        XCTAssertThrowsError(try ExactUnitConversion.convert("1", from: .pascal, to: .metre)) {
            XCTAssertEqual($0 as? ExactUnitConversion.Failure, .incompatibleUnits)
        }
    }
    func testSpeedReferencesAndDimensionChecks() throws {
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .metrePerSecond, to: .kilometrePerHour), "18/5")
        XCTAssertEqual(try ExactUnitConversion.convert("60", from: .milePerHour, to: .kilometrePerHour), "301752/3125")
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .knot, to: .kilometrePerHour), "463/250")
        XCTAssertEqual(try ExactUnitConversion.convert("-10", from: .metrePerSecond, to: .kilometrePerHour), "-36")
        XCTAssertThrowsError(try ExactUnitConversion.convert("1", from: .metrePerSecond, to: .metre)) {
            XCTAssertEqual($0 as? ExactUnitConversion.Failure, .incompatibleUnits)
        }
    }
    func testDaysAndWeeksUseExactFixedDurations() throws {
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .day, to: .hour), "24")
        XCTAssertEqual(try ExactUnitConversion.convert("1/2", from: .week, to: .day), "7/2")
        XCTAssertEqual(try ExactUnitConversion.convert("36", from: .hour, to: .day), "3/2")
        XCTAssertEqual(try ExactUnitConversion.convert("-14", from: .day, to: .week), "-2")
        XCTAssertThrowsError(try ExactUnitConversion.convert("1", from: .week, to: .metre)) {
            XCTAssertEqual($0 as? ExactUnitConversion.Failure, .incompatibleUnits)
        }
    }
    func testLargeTemperatureConversionAvoidsKelvinIntermediate() throws {
        XCTAssertEqual(try ExactUnitConversion.convert("5000000000000000000", from: .celsius, to: .fahrenheit), "9000000000000000032")
        XCTAssertEqual(try ExactUnitConversion.convert("9000000000000000032", from: .fahrenheit, to: .celsius), "5000000000000000000")
        XCTAssertThrowsError(try ExactUnitConversion.convert("-273.16", from: .celsius, to: .fahrenheit)) {
            XCTAssertEqual($0 as? ExactUnitConversion.Failure, .belowAbsoluteZero)
        }
    }
    func testNonTemperatureUnitAnchors() throws {
        let anchors: [(ExactUnitConversion.Unit, ExactUnitConversion.Unit, String)] = [
            (.centimetre, .metre, "1/100"), (.kilometre, .metre, "1000"),
            (.inch, .metre, "127/5000"), (.foot, .metre, "381/1250"),
            (.yard, .metre, "1143/1250"), (.mile, .metre, "201168/125"),
            (.gram, .kilogram, "1/1000"), (.milligram, .kilogram, "1/1000000"),
            (.pound, .kilogram, "45359237/100000000"), (.ounce, .kilogram, "45359237/1600000000"),
            (.minute, .second, "60"), (.hour, .second, "3600"),
            (.day, .second, "86400"), (.week, .second, "604800"),
            (.squareCentimetre, .squareMetre, "1/10000"), (.squareKilometre, .squareMetre, "1000000"),
            (.hectare, .squareMetre, "10000"), (.acre, .squareMetre, "316160658/78125"),
            (.squareFoot, .squareMetre, "145161/1562500"),
            (.litre, .cubicMetre, "1/1000"), (.millilitre, .cubicMetre, "1/1000000"),
            (.usLiquidGallon, .cubicMetre, "473176473/125000000000"),
            (.usLiquidQuart, .cubicMetre, "473176473/500000000000"),
            (.usLiquidPint, .cubicMetre, "473176473/1000000000000"),
            (.usFluidOunce, .cubicMetre, "473176473/16000000000000"),
            (.kilometrePerHour, .metrePerSecond, "5/18"), (.milePerHour, .metrePerSecond, "1397/3125"),
            (.knot, .metrePerSecond, "463/900"),
            (.kilopascal, .pascal, "1000"), (.megapascal, .pascal, "1000000"),
            (.bar, .pascal, "100000"), (.standardAtmosphere, .pascal, "101325"), (.torr, .pascal, "20265/152"),
            (.kilojoule, .joule, "1000"), (.wattHour, .joule, "3600"), (.kilowattHour, .joule, "3600000"),
            (.thermochemicalCalorie, .joule, "523/125"), (.thermochemicalKilocalorie, .joule, "4184"),
            (.kelvinDifference, .celsiusDifference, "1"), (.fahrenheitDifference, .celsiusDifference, "5/9")
        ]
        for (unit, base, expected) in anchors {
            XCTAssertEqual(try ExactUnitConversion.convert("1", from: unit, to: base), expected, "\(unit)")
            XCTAssertEqual(try ExactUnitConversion.convert(expected, from: base, to: unit), "1", "\(unit)")
        }
        XCTAssertEqual(Set(anchors.map(\.0)).count, ExactUnitConversion.Unit.allCases.filter { $0.category != .temperature }.count - 9)
    }
    func testDirectScaleAvoidsCanonicalOverflow() throws {
        XCTAssertEqual(try ExactUnitConversion.convert("10000000000000000", from: .mile, to: .kilometre), "16093440000000000")
        XCTAssertEqual(try ExactUnitConversion.convert("-10000000000000000", from: .mile, to: .kilometre), "-16093440000000000")
        XCTAssertEqual(try ExactUnitConversion.convert("16093440000000000", from: .kilometre, to: .mile), "10000000000000000")
        for from in ExactUnitConversion.Unit.allCases where from.category != .temperature {
            for to in ExactUnitConversion.Unit.allCases where to.category == from.category {
                let converted = try ExactUnitConversion.convert("1", from: from, to: to)
                XCTAssertEqual(try ExactUnitConversion.convert(converted, from: to, to: from), "1", "\(from) → \(to)")
            }
        }
    }
    func testImperialMassReferences() throws {
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .pound, to: .gram), "45359237/100000")
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .pound, to: .ounce), "16")
        XCTAssertEqual(try ExactUnitConversion.convert("8", from: .ounce, to: .pound), "1/2")
        XCTAssertEqual(try ExactUnitConversion.convert("45359237/100000", from: .gram, to: .pound), "1")
        XCTAssertThrowsError(try ExactUnitConversion.convert("1", from: .pound, to: .inch)) {
            XCTAssertEqual($0 as? ExactUnitConversion.Failure, .incompatibleUnits)
        }
    }
    func testSameUnitAvoidsIntermediateOverflow() throws {
        let large = "9223372036854775807"
        for unit in ExactUnitConversion.Unit.allCases where unit.category != .temperature {
            XCTAssertEqual(try ExactUnitConversion.convert(large, from: unit, to: unit), large)
            XCTAssertEqual(try ExactUnitConversion.convert("2/4", from: unit, to: unit), "1/2")
            XCTAssertThrowsError(try ExactUnitConversion.convert("1/0", from: unit, to: unit))
        }
        for (unit, input): (ExactUnitConversion.Unit, String) in [(.kelvin, "-1"), (.celsius, "-273.16"), (.fahrenheit, "-459.68")] {
            XCTAssertThrowsError(try ExactUnitConversion.convert(input, from: unit, to: unit)) {
                XCTAssertEqual($0 as? ExactUnitConversion.Failure, .belowAbsoluteZero)
            }
        }
        for unit: ExactUnitConversion.Unit in [.kelvin, .celsius, .fahrenheit] {
            XCTAssertEqual(try ExactUnitConversion.convert(large, from: unit, to: unit), large)
        }
        XCTAssertEqual(try ExactUnitConversion.convert("-273.15", from: .celsius, to: .celsius), "-5463/20")
        XCTAssertEqual(try ExactUnitConversion.convert("-459.67", from: .fahrenheit, to: .fahrenheit), "-45967/100")
        XCTAssertThrowsError(try ExactUnitConversion.convert("-9223372036854775807", from: .fahrenheit, to: .fahrenheit)) {
            XCTAssertEqual($0 as? ExactUnitConversion.Failure, .belowAbsoluteZero)
        }
    }
    func testImperialLengthReferencesAndRoundTrips() throws {
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .inch, to: .centimetre), "127/50")
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .foot, to: .inch), "12")
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .yard, to: .foot), "3")
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .mile, to: .foot), "5280")
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .mile, to: .metre), "201168/125")
        XCTAssertEqual(try ExactUnitConversion.convert("1/2", from: .foot, to: .inch), "6")
        let units: [ExactUnitConversion.Unit] = [.metre, .centimetre, .kilometre, .inch, .foot, .yard, .mile]
        for from in units { for to in units {
            let converted = try ExactUnitConversion.convert("7/3", from: from, to: to)
            XCTAssertEqual(try ExactUnitConversion.convert(converted, from: to, to: from), "7/3")
        } }
        XCTAssertThrowsError(try ExactUnitConversion.convert("1", from: .inch, to: .squareMetre)) {
            XCTAssertEqual($0 as? ExactUnitConversion.Failure, .incompatibleUnits)
        }
    }
    func testAreaVolumeAndDimensionalBoundaries() throws {
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .hectare, to: .squareMetre), "10000")
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .acre, to: .squareFoot), "43560")
        XCTAssertEqual(try ExactUnitConversion.convert("43560", from: .squareFoot, to: .acre), "1")
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .squareMetre, to: .squareCentimetre), "10000")
        XCTAssertEqual(try ExactUnitConversion.convert("1/2", from: .squareKilometre, to: .squareMetre), "500000")
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .cubicMetre, to: .litre), "1000")
        XCTAssertEqual(try ExactUnitConversion.convert("250", from: .millilitre, to: .litre), "1/4")
        for group: [ExactUnitConversion.Unit] in [[.squareMetre, .squareCentimetre, .squareKilometre], [.cubicMetre, .litre, .millilitre]] {
            for from in group { for to in group {
                let converted = try ExactUnitConversion.convert("7/3", from: from, to: to)
                XCTAssertEqual(try ExactUnitConversion.convert(converted, from: to, to: from), "7/3")
            } }
        }
        XCTAssertThrowsError(try ExactUnitConversion.convert("1", from: .squareMetre, to: .metre)) { XCTAssertEqual($0 as? ExactUnitConversion.Failure, .incompatibleUnits) }
        XCTAssertThrowsError(try ExactUnitConversion.convert("1", from: .litre, to: .squareMetre)) { XCTAssertEqual($0 as? ExactUnitConversion.Failure, .incompatibleUnits) }
    }
    func testUSLiquidVolumeReferences() throws {
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .usLiquidGallon, to: .usFluidOunce), "128")
        XCTAssertEqual(try ExactUnitConversion.convert("16", from: .usFluidOunce, to: .usLiquidPint), "1")
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .usFluidOunce, to: .millilitre), "473176473/16000000")
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .usLiquidGallon, to: .litre), "473176473/125000000")
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .usLiquidGallon, to: .usLiquidQuart), "4")
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .usLiquidGallon, to: .usLiquidPint), "8")
        XCTAssertEqual(try ExactUnitConversion.convert("1/2", from: .usLiquidQuart, to: .usLiquidPint), "1")
        XCTAssertThrowsError(try ExactUnitConversion.convert("1", from: .usLiquidGallon, to: .metre)) {
            XCTAssertEqual($0 as? ExactUnitConversion.Failure, .incompatibleUnits)
        }
    }
    func testEnergyReferencesAndDimensionIsolation() throws {
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .kilowattHour, to: .kilojoule), "3600")
        XCTAssertEqual(try ExactUnitConversion.convert("1", from: .thermochemicalKilocalorie, to: .joule), "4184")
        XCTAssertEqual(try ExactUnitConversion.convert("1/2", from: .thermochemicalKilocalorie, to: .thermochemicalCalorie), "500")
        XCTAssertEqual(try ExactUnitConversion.convert("523", from: .joule, to: .thermochemicalCalorie), "125")
        XCTAssertThrowsError(try ExactUnitConversion.convert("1", from: .joule, to: .pascal)) {
            XCTAssertEqual($0 as? ExactUnitConversion.Failure, .incompatibleUnits)
        }
    }
    func testTemperatureDifferencesAreNotAbsoluteTemperatures() throws {
        XCTAssertEqual(try ExactUnitConversion.convert("10", from: .celsiusDifference, to: .fahrenheitDifference), "18")
        XCTAssertEqual(try ExactUnitConversion.convert("-18", from: .fahrenheitDifference, to: .kelvinDifference), "-10")
        XCTAssertEqual(try ExactUnitConversion.convert("-300", from: .kelvinDifference, to: .celsiusDifference), "-300")
        XCTAssertEqual(try ExactUnitConversion.convert("0", from: .celsiusDifference, to: .fahrenheitDifference), "0")
        XCTAssertThrowsError(try ExactUnitConversion.convert("1", from: .celsiusDifference, to: .celsius)) {
            XCTAssertEqual($0 as? ExactUnitConversion.Failure, .incompatibleUnits)
        }
        XCTAssertThrowsError(try ExactUnitConversion.convert("1", from: .fahrenheit, to: .fahrenheitDifference)) {
            XCTAssertEqual($0 as? ExactUnitConversion.Failure, .incompatibleUnits)
        }
    }
    func testMassTimeAndRoundTrips() throws {
        XCTAssertEqual(try ExactUnitConversion.convert("1/2", from: .kilogram, to: .milligram), "500000")
        XCTAssertEqual(try ExactUnitConversion.convert("250", from: .milligram, to: .gram), "1/4")
        XCTAssertEqual(try ExactUnitConversion.convert("1/2", from: .hour, to: .second), "1800")
        XCTAssertEqual(try ExactUnitConversion.convert("90", from: .second, to: .minute), "3/2")
        for group: [ExactUnitConversion.Unit] in [[.kilogram, .gram, .milligram], [.hour, .minute, .second]] {
            for from in group { for to in group {
                let converted = try ExactUnitConversion.convert("7/3", from: from, to: to)
                XCTAssertEqual(try ExactUnitConversion.convert(converted, from: to, to: from), "7/3")
            } }
        }
        XCTAssertThrowsError(try ExactUnitConversion.convert("1", from: .gram, to: .second)) { XCTAssertEqual($0 as? ExactUnitConversion.Failure, .incompatibleUnits) }
    }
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
        for unit: ExactUnitConversion.Unit in [.celsius, .fahrenheit, .kelvin] {
            for destination: ExactUnitConversion.Unit in [.celsius, .fahrenheit, .kelvin] {
                XCTAssertThrowsError(try ExactUnitConversion.convert("-9223372036854775807", from: unit, to: destination)) {
                    XCTAssertEqual($0 as? ExactUnitConversion.Failure, .belowAbsoluteZero)
                }
            }
        }
        XCTAssertThrowsError(try ExactUnitConversion.convert("-2731500000000000001/10000000000000000", from: .celsius, to: .fahrenheit)) {
            XCTAssertEqual($0 as? ExactUnitConversion.Failure, .belowAbsoluteZero)
        }
    }
}
