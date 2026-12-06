import Foundation
import XCTest
@testable import MathEditorCore

final class ExactComplexTests: XCTestCase {
    func testIndependentScaledDivisionReferences() throws {
        struct References: Decodable {
            struct Case: Decodable { let a, b, c, d, real, imaginary: String }
            let schema: String
            let cases: [Case]
        }
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/complex-division-reference.json"))
        let references = try JSONDecoder().decode(References.self, from: data)
        XCTAssertEqual(references.schema, "papercalc.complex-division-reference/1")
        XCTAssertEqual(references.cases.count, 256)
        for item in references.cases {
            let value = try ExactComplex(real: item.a, imaginary: item.b)
            let divisor = try ExactComplex(real: item.c, imaginary: item.d)
            let quotient = try value.divided(by: divisor)
            XCTAssertEqual(quotient.real, item.real, "\(item.a), \(item.b), \(item.c), \(item.d)")
            XCTAssertEqual(quotient.imaginary, item.imaginary, "\(item.a), \(item.b), \(item.c), \(item.d)")
        }
    }
    func testPrincipalSquareRootOfComplexRationals() throws {
        let examples: [(String, String, String)] = [("3", "4", "2 + i"), ("3", "-4", "2 - i"), ("-3", "4", "1 + 2i"), ("3/4", "1", "1 + 1/2i"), ("-4", "0", "2i"), ("0", "0", "0")]
        for (real, imaginary, expected) in examples {
            let original = try ExactComplex(real: real, imaginary: imaginary)
            let root = try original.principalSquareRoot()
            XCTAssertEqual(root.formatted, expected)
            XCTAssertEqual(try root.multiplied(by: root), original)
        }
        XCTAssertThrowsError(try ExactComplex(real: "1", imaginary: "1").principalSquareRoot()) { XCTAssertEqual($0 as? ExactCalculation.Failure, .unsupported) }
        for (input, expected) in [("2000000000000000000", "1000000000 + 1000000000i"),
                                  ("-2000000000000000000", "1000000000 - 1000000000i")] {
            let original = try ExactComplex(real: "0", imaginary: input)
            let root = try original.principalSquareRoot()
            XCTAssertEqual(root.formatted, expected)
            XCTAssertEqual(try root.multiplied(by: root), original)
        }
        for (imaginary, expected) in [("4000000000000000000", "2000000000 + 1000000000i"),
                                      ("-4000000000000000000", "2000000000 - 1000000000i")] {
            let original = try ExactComplex(real: "3000000000000000000", imaginary: imaginary)
            let root = try original.principalSquareRoot()
            XCTAssertEqual(root.formatted, expected)
            XCTAssertEqual(try root.multiplied(by: root), original)
        }
        for (real, imaginary, expected) in [("4590000000000000000", "2200000000000000000", "2200000000 + 500000000i"),
                                             ("-4590000000000000000", "2200000000000000000", "500000000 + 2200000000i"),
                                             ("4590000000000000000", "-2200000000000000000", "2200000000 - 500000000i")] {
            let original = try ExactComplex(real: real, imaginary: imaginary)
            let root = try original.principalSquareRoot()
            XCTAssertEqual(root.formatted, expected)
            XCTAssertEqual(try root.multiplied(by: root), original)
        }
        XCTAssertThrowsError(try ExactComplex(real: "0", imaginary: "1").principalSquareRoot())
    }
    func testPrincipalSquareRootOfRealRational() throws {
        XCTAssertEqual(try ExactComplex.principalSquareRoot(ofReal: "-4").formatted, "2i")
        XCTAssertEqual(try ExactComplex.principalSquareRoot(ofReal: "-1/4").formatted, "1/2i")
        XCTAssertEqual(try ExactComplex.principalSquareRoot(ofReal: "9/16").formatted, "3/4")
        XCTAssertEqual(try ExactComplex.principalSquareRoot(ofReal: "0").formatted, "0")
        XCTAssertThrowsError(try ExactComplex.principalSquareRoot(ofReal: "-2")) { XCTAssertEqual($0 as? ExactCalculation.Failure, .unsupported) }
        XCTAssertThrowsError(try ExactComplex.principalSquareRoot(ofReal: "1/0"))
        for (input, expected) in [("4000000000000000000", "2000000000"), ("-4000000000000000000", "2000000000i")] {
            let original = try ExactComplex(real: input, imaginary: "0")
            let root = try original.principalSquareRoot()
            XCTAssertEqual(root.formatted, expected)
            XCTAssertEqual(try root.multiplied(by: root), original)
        }
    }
    func testBoundedRadicalSquareRoots() throws {
        XCTAssertEqual(try ExactComplex.principalSquareRootText(ofReal: "-2"), "sqrt(2)i")
        XCTAssertEqual(try ExactComplex.principalSquareRootText(ofReal: "-8"), "2*sqrt(2)i")
        XCTAssertEqual(try ExactComplex.principalSquareRootText(ofReal: "-1/2"), "1/2*sqrt(2)i")
        XCTAssertEqual(try ExactComplex.principalSquareRootText(ofReal: "2"), "sqrt(2)")
        XCTAssertEqual(try ExactComplex.principalSquareRootText(ofReal: "-4"), "2i")
        XCTAssertThrowsError(try ExactComplex.principalSquareRootText(ofReal: "-1001"))
    }
    func testArithmeticAndFormatting() throws {
        let a = try ExactComplex(real: "1", imaginary: "2")
        let b = try ExactComplex(real: "3", imaginary: "-4")
        XCTAssertEqual(try a.adding(b).formatted, "4 - 2i")
        XCTAssertEqual(try a.subtracting(b).formatted, "-2 + 6i")
        XCTAssertEqual(try a.multiplied(by: b).formatted, "11 + 2i")
        XCTAssertEqual(try a.divided(by: b).formatted, "-1/5 + 2/5i")
        XCTAssertEqual(try ExactComplex(real: "0", imaginary: "-1").formatted, "-i")
        XCTAssertEqual(try ExactComplex(real: "1/2", imaginary: "0").formatted, "1/2")
        XCTAssertEqual(try a.divided(by: a).formatted, "1")
    }
    func testDivisionAvoidsUnnecessaryIntermediateOverflow() throws {
        let value = try ExactComplex(real: "6000000000", imaginary: "8000000000")
        let divisor = try ExactComplex(real: "4000000000", imaginary: "0")
        XCTAssertEqual(try value.divided(by: divisor).formatted, "3/2 + 2i")
        let imaginaryDivisor = try ExactComplex(real: "0", imaginary: "4000000000")
        XCTAssertEqual(try value.divided(by: imaginaryDivisor).formatted, "2 - 3/2i")
        let negativeDivisor = try ExactComplex(real: "0", imaginary: "-4000000000")
        XCTAssertEqual(try value.divided(by: negativeDivisor).formatted, "-2 + 3/2i")
        let generalDivisor = try ExactComplex(real: "3000000000", imaginary: "4000000000")
        XCTAssertEqual(try value.divided(by: generalDivisor).formatted, "2")
        let generalValue = try ExactComplex(real: "1000000000", imaginary: "7000000000")
        XCTAssertEqual(try generalValue.divided(by: generalDivisor).formatted, "31/25 + 17/25i")
        let signedDivisor = try ExactComplex(real: "-3000000000", imaginary: "4000000000")
        XCTAssertEqual(try value.divided(by: signedDivisor).formatted, "14/25 - 48/25i")
        let fractionalValue = try ExactComplex(real: "2000000000/7", imaginary: "8000000000/21")
        let fractionalDivisor = try ExactComplex(real: "1000000000/7", imaginary: "4000000000/21")
        XCTAssertEqual(try fractionalValue.divided(by: fractionalDivisor).formatted, "2")
        let fractionalNontrivial = try ExactComplex(real: "1000000000/21", imaginary: "7000000000/21")
        XCTAssertEqual(try fractionalNontrivial.divided(by: fractionalDivisor).formatted, "31/25 + 17/25i")
        let hugeDenominator = try ExactComplex(real: "1/4000000007", imaginary: "1/4000000009")
        XCTAssertThrowsError(try value.divided(by: hugeDenominator))
        let oversizedNumerator = try ExactComplex(real: "9223372036854775807/2", imaginary: "1/3")
        XCTAssertThrowsError(try value.divided(by: oversizedNumerator))
        let coprime = try ExactComplex(real: "4000000001", imaginary: "4000000000")
        XCTAssertThrowsError(try value.divided(by: coprime))
        let large = try ExactComplex(real: "9223372036854775807", imaginary: "-9223372036854775807")
        XCTAssertEqual(try large.divided(by: large).formatted, "1")
        let zero = try ExactComplex(real: "0", imaginary: "0")
        XCTAssertThrowsError(try zero.divided(by: zero)) { XCTAssertEqual($0 as? ExactComplex.Failure, .divisionByZero) }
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
