import Foundation
import XCTest
@testable import MathEditorCore

final class ExactVectorTests: XCTestCase {
    func testRadicalUnitVectorsAgainstSymbolicReferences() throws {
        struct References: Decodable {
            struct Case: Decodable { let components, normalized: [String] }
            let schema: String
            let cases: [Case]
        }
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/radical-unit-vector-reference.json"))
        let reference = try JSONDecoder().decode(References.self, from: data)
        XCTAssertEqual(reference.schema, "papercalc.radical-unit-vector-reference/1")
        XCTAssertEqual(reference.cases.count, 144)
        for item in reference.cases {
            XCTAssertEqual(try ExactVector(item.components).normalizedComponents(), item.normalized, "\(item.components)")
        }
    }
    func testUnitVectorsAgainstExactCoordinateReferences() throws {
        struct References: Decodable {
            struct Case: Decodable { let components, normalized: [String] }
            let schema: String
            let cases: [Case]
        }
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/unit-vector-reference.json"))
        let reference = try JSONDecoder().decode(References.self, from: data)
        XCTAssertEqual(reference.schema, "papercalc.unit-vector-reference/1")
        XCTAssertEqual(reference.cases.count, 128)
        for item in reference.cases {
            XCTAssertEqual(try ExactVector(item.components).normalized().values, item.normalized, "\(item.components)")
        }
    }
    func testRationalUnitVectorAndUnsupportedDirections() throws {
        XCTAssertEqual(try ExactVector(["3", "4"]).normalized().values, ["3/5", "4/5"])
        XCTAssertEqual(try ExactVector(["3/10", "-2/5"]).normalized().values, ["3/5", "-4/5"])
        XCTAssertEqual(try ExactVector(["-9", "0", "0"]).normalized().values, ["-1", "0", "0"])
        XCTAssertThrowsError(try ExactVector(["0", "0"]).normalized()) { XCTAssertEqual($0 as? ExactVector.Failure, .zeroMagnitude) }
        XCTAssertThrowsError(try ExactVector(["1", "1"]).normalized()) { XCTAssertEqual($0 as? ExactCalculation.Failure, .unsupported) }
    }
    func testRadicalUnitVectorComponents() throws {
        XCTAssertEqual(try ExactVector(["1", "1"]).normalizedComponents(), ["1/2*sqrt(2)", "1/2*sqrt(2)"])
        XCTAssertEqual(try ExactVector(["1/2", "-1/2"]).normalizedComponents(), ["1/2*sqrt(2)", "-1/2*sqrt(2)"])
        XCTAssertEqual(try ExactVector(["1/2", "1/3"]).normalizedComponents(), ["3/13*sqrt(13)", "2/13*sqrt(13)"])
        XCTAssertEqual(try ExactVector(["3000000000", "-3000000000"]).normalizedComponents(), ["1/2*sqrt(2)", "-1/2*sqrt(2)"])
        XCTAssertEqual(try ExactVector(["1", "2", "0"]).normalizedComponents(), ["1/5*sqrt(5)", "2/5*sqrt(5)", "0"])
        XCTAssertEqual(try ExactVector(["3", "4"]).normalizedComponents(), ["3/5", "4/5"])
        XCTAssertThrowsError(try ExactVector(["0", "0"]).normalizedComponents()) { XCTAssertEqual($0 as? ExactVector.Failure, .zeroMagnitude) }
    }
    func testIndependentScaledPythagoreanReferences() throws {
        struct References: Decodable {
            struct Case: Decodable { let components: [String]; let norm: String }
            let schema: String
            let cases: [Case]
        }
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/vector-norm-reference.json"))
        let references = try JSONDecoder().decode(References.self, from: data)
        XCTAssertEqual(references.schema, "papercalc.vector-norm-reference/1")
        XCTAssertEqual(references.cases.count, 128)
        for item in references.cases {
            XCTAssertEqual(try ExactVector(item.components).magnitude(), item.norm, "\(item.components)")
            let unit = try ExactVector(item.components).normalized()
            XCTAssertEqual(try unit.dot(unit), "1", "\(item.components)")
        }
    }
    func testCancelledSingleComponentMagnitudeStops() async throws {
        let vector = try ExactVector(["-9223372036854775807", "0"])
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try vector.magnitude()
        }
        do { _ = try await task.value; XCTFail("cancelled magnitude returned a value") }
        catch is CancellationError { }
        catch { XCTFail("unexpected error: \(error)") }
    }
    func testExactMagnitude() throws {
        XCTAssertEqual(try ExactVector(["3", "4"]).magnitude(), "5")
        XCTAssertEqual(try ExactVector(["1", "1"]).magnitude(), "sqrt(2)")
        XCTAssertEqual(try ExactVector(["1/2", "-1/2"]).magnitude(), "1/2*sqrt(2)")
        XCTAssertEqual(try ExactVector(["0", "0", "0"]).magnitude(), "0")
        XCTAssertEqual(try ExactVector(["-9223372036854775807"]).magnitude(), "9223372036854775807")
        XCTAssertEqual(try ExactVector(["0", "-9223372036854775807/3", "0"]).magnitude(), "9223372036854775807/3")
        XCTAssertEqual(try ExactVector(["3000000000", "4000000000"]).magnitude(), "5000000000")
        XCTAssertEqual(try ExactVector(["-3000000000", "0", "4000000000"]).magnitude(), "5000000000")
        XCTAssertEqual(try ExactVector(["3000000000", "3000000000"]).magnitude(), "3000000000*sqrt(2)")
        XCTAssertEqual(try ExactVector(["2000000000", "4000000000"]).magnitude(), "2000000000*sqrt(5)")
        XCTAssertEqual(try ExactVector(["3000000000/7", "4000000000/7"]).magnitude(), "5000000000/7")
        XCTAssertEqual(try ExactVector(["0", "-3000000000/7", "3000000000/7"]).magnitude(), "3000000000/7*sqrt(2)")
        XCTAssertEqual(try ExactVector(["1/4000000000", "1/4000000000"]).magnitude(), "1/4000000000*sqrt(2)")
        XCTAssertEqual(try ExactVector(["1000000000/7", "4000000000/21"]).magnitude(), "5000000000/21")
        XCTAssertEqual(try ExactVector(["1000000000/7", "-2000000000/21"]).magnitude(), "1000000000/21*sqrt(13)")
        XCTAssertThrowsError(try ExactVector(["1/4000000007", "1/4000000009"]).magnitude())
        XCTAssertThrowsError(try ExactVector(["9223372036854775807/2", "1/3"]).magnitude())
        XCTAssertEqual(try ExactVector(["9223372036854775807", "9223372036854775807"]).magnitude(), "9223372036854775807*sqrt(2)")
        XCTAssertThrowsError(try ExactVector(["1001", "1"]).magnitude()) { XCTAssertEqual($0 as? ExactCalculation.Failure, .unsupported) }
    }
    func testExactArithmeticAndCrossProductOrientation() throws {
        let a = try ExactVector(["1/2", "-2", "3"])
        let b = try ExactVector(["4", "1/2", "-1"])
        XCTAssertEqual(try a.adding(b).values, ["9/2", "-3/2", "2"])
        XCTAssertEqual(try a.subtracting(b).values, ["-7/2", "-5/2", "4"])
        XCTAssertEqual(try a.scaled(by: "-1/2").values, ["-1/4", "1", "-3/2"])
        XCTAssertEqual(try a.dot(b), "-2")
        XCTAssertEqual(try a.cross(b).values, ["1/2", "25/2", "33/4"])
        XCTAssertEqual(try b.cross(a).values, ["-1/2", "-25/2", "-33/4"])
        XCTAssertEqual(try a.dot(a.cross(b)), "0")
        XCTAssertEqual(try b.dot(a.cross(b)), "0")
    }

    func testDimensionsValidationAndOverflow() throws {
        let six = try ExactVector(["1", "2", "3", "4", "5", "6"])
        XCTAssertEqual(try six.dot(six), "91")
        XCTAssertThrowsError(try ExactVector([])) { XCTAssertEqual($0 as? ExactVector.Failure, .invalidDimension) }
        XCTAssertThrowsError(try ExactVector(Array(repeating: "0", count: 7))) { XCTAssertEqual($0 as? ExactVector.Failure, .invalidDimension) }
        XCTAssertThrowsError(try ExactVector(["1/0"]))
        let two = try ExactVector(["1", "2"])
        XCTAssertThrowsError(try two.dot(six)) { XCTAssertEqual($0 as? ExactVector.Failure, .incompatibleDimensions) }
        XCTAssertThrowsError(try two.adding(six)) { XCTAssertEqual($0 as? ExactVector.Failure, .incompatibleDimensions) }
        XCTAssertThrowsError(try two.subtracting(six)) { XCTAssertEqual($0 as? ExactVector.Failure, .incompatibleDimensions) }
        XCTAssertThrowsError(try two.cross(two)) { XCTAssertEqual($0 as? ExactVector.Failure, .crossRequiresThreeDimensions) }
        let huge = try ExactVector(["9223372036854775807"])
        XCTAssertThrowsError(try huge.dot(huge))
        XCTAssertEqual(huge.values, ["9223372036854775807"])
    }
}
