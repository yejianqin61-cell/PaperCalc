import XCTest
@testable import MathEditorCore

final class ExactMatrixTests: XCTestCase {
    func testDeterminantCancelsAcrossFractionPivots() throws {
        let a = "4000000007/4000000009"
        let b = "4000000037/4000000087"
        let c = "4000000087/4000000037"
        let rows = [[a, "0", "0"], ["0", b, "0"], ["0", "0", c]]
        XCTAssertEqual(try ExactMatrix(rows: rows).determinant(), a)
        var swapped = rows
        swapped.swapAt(0, 1)
        XCTAssertEqual(try ExactMatrix(rows: swapped).determinant(), "-" + a)
    }
    func testSixBySixFractionPivotBacktrackingAndOverflow() throws {
        let diagonal = ["4000000007/4000000009", "4000000037/4000000087", "4000000087/4000000037", "1", "1", "1"]
        let rows = (0..<6).map { row in (0..<6).map { column in row == column ? diagonal[row] : "0" } }
        XCTAssertEqual(try ExactMatrix(rows: rows).determinant(), diagonal[0])
        let overflow = ["2001", "2003", "2007", "2009", "2013", "2019"]
        let overflowRows = (0..<6).map { row in (0..<6).map { column in row == column ? overflow[row] : "0" } }
        XCTAssertThrowsError(try ExactMatrix(rows: overflowRows).determinant()) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .outOfRange)
        }
    }
    func testLargeReciprocalPivotPermutationsMatchKnownProduct() throws {
        func permutations(_ values: [String]) -> [[String]] {
            if values.isEmpty { return [[]] }
            return values.indices.flatMap { index in
                var rest = values
                let first = rest.remove(at: index)
                return permutations(rest).map { [first] + $0 }
            }
        }
        let factors = ["3037000500", "3037000501", "1/3037000500", "1/3037000501"]
        let arrangements = permutations(factors)
        XCTAssertEqual(arrangements.count, 24)
        for arrangement in arrangements {
            for negative in [false, true] {
                var diagonal = arrangement
                if negative { diagonal[0] = "-" + diagonal[0] }
                let rows = (0..<4).map { row in (0..<4).map { column in row == column ? diagonal[row] : "0" } }
                XCTAssertEqual(try ExactMatrix(rows: rows).determinant(), negative ? "-1" : "1", "\(diagonal)")
            }
        }
    }
    func testDeterminantCanCancelLargePivots() throws {
        let value = "3037000500", reciprocal = "1/3037000500"
        let rows = [[value, "0", "0", "0"], ["0", value, "0", "0"], ["0", "0", reciprocal, "0"], ["0", "0", "0", reciprocal]]
        XCTAssertEqual(try ExactMatrix(rows: rows).determinant(), "1")
        var swapped = rows
        swapped.swapAt(0, 1)
        XCTAssertEqual(try ExactMatrix(rows: swapped).determinant(), "-1")
        let overflow = [[value, "0", "0"], ["0", value, "0"], ["0", "0", "1"]]
        XCTAssertThrowsError(try ExactMatrix(rows: overflow).determinant()) { XCTAssertEqual($0 as? ExactCalculation.Failure, .outOfRange) }
    }
    func testSingularDeterminantDoesNotMultiplyLargePivotsFirst() throws {
        let maximum = "9223372036854775807"
        let singular = try ExactMatrix(rows: [[maximum, "0", "0"], ["0", maximum, "0"], ["0", "0", "0"]])
        XCTAssertEqual(try singular.determinant(), "0")
        let eliminated = try ExactMatrix(rows: [[maximum, "0", "0"], ["0", maximum, "1"], ["0", maximum, "1"]])
        XCTAssertEqual(try eliminated.determinant(), "0")
        let nonSingular = try ExactMatrix(rows: [[maximum, "0", "0"], ["0", maximum, "0"], ["0", "0", "1"]])
        XCTAssertThrowsError(try nonSingular.determinant()) { XCTAssertEqual($0 as? ExactCalculation.Failure, .outOfRange) }
    }
    func testIntegerPowersAndBounds() throws {
        let matrix = try ExactMatrix(rows: [["1", "1"], ["0", "1"]])
        XCTAssertEqual(try matrix.raised(to: 3).rows, [["1", "3"], ["0", "1"]])
        XCTAssertEqual(try matrix.raised(to: -2).rows, [["1", "-2"], ["0", "1"]])
        let zero = try ExactMatrix(rows: [["0", "0"], ["0", "0"]])
        XCTAssertEqual(try zero.raised(to: 0).rows, [["1", "0"], ["0", "1"]])
        XCTAssertThrowsError(try zero.raised(to: -1)) { XCTAssertEqual($0 as? ExactMatrix.Failure, .singular) }
        XCTAssertThrowsError(try matrix.raised(to: 11)) { XCTAssertEqual($0 as? ExactMatrix.Failure, .invalidExponent) }
        XCTAssertThrowsError(try ExactMatrix(rows: [["1", "2"]]).raised(to: 0)) { XCTAssertEqual($0 as? ExactMatrix.Failure, .requiresSquareMatrix) }
    }
    func testRectangularRankAndIndependentTwoByTwoReferences() throws {
        XCTAssertEqual(try ExactMatrix(rows: [["0", "0", "0"], ["0", "0", "0"]]).rank(), 0)
        XCTAssertEqual(try ExactMatrix(rows: [["0", "1", "2"], ["0", "2", "4"]]).rank(), 1)
        XCTAssertEqual(try ExactMatrix(rows: [["0", "1", "2"], ["0", "2", "5"]]).rank(), 2)
        XCTAssertEqual(try ExactMatrix(rows: [["1/2", "1"], ["1", "2"], ["-1", "-2"]]).rank(), 1)
        let identity = (0..<6).map { i in (0..<6).map { j in i == j ? "1" : "0" } }
        XCTAssertEqual(try ExactMatrix(rows: identity).rank(), 6)
        for a in -1...1 { for b in -1...1 { for c in -1...1 { for d in -1...1 {
            let expected = a * d - b * c != 0 ? 2 : ([a, b, c, d].allSatisfy { $0 == 0 } ? 0 : 1)
            let matrix = try ExactMatrix(rows: [[String(a), String(b)], [String(c), String(d)]])
            XCTAssertEqual(try matrix.rank(), expected, "\(a),\(b),\(c),\(d)")
        } } } }
    }
    func testTraceRetainsOriginalRationalOrderWhenItAvoidsOverflow() throws {
        let diagonal = ["-1/7", "2/3000000019", "-2/3000000019", "-1/4000000007", "-1/3", "2/4000000007"]
        let rows = (0..<6).map { row in (0..<6).map { column in row == column ? diagonal[row] : "0" } }
        XCTAssertEqual(try ExactMatrix(rows: rows).trace(), "-40000000049/84000000147")
    }
    func testTraceHandlesCancellationNearIntegerLimit() throws {
        let maximum = "9223372036854775807"
        let matrix = try ExactMatrix(rows: [[maximum, "0", "0"], ["0", "1", "0"], ["0", "0", "-1"]])
        XCTAssertEqual(try matrix.trace(), maximum)
        let negative = try ExactMatrix(rows: [["-" + maximum, "0", "0"], ["0", "-1", "0"], ["0", "0", "1"]])
        XCTAssertEqual(try negative.trace(), "-" + maximum)
    }
    func testTraceOnSquareMatricesAndInvalidInputs() throws {
        XCTAssertEqual(try ExactMatrix(rows: [["-2/3"]]).trace(), "-2/3")
        XCTAssertEqual(try ExactMatrix(rows: [["1/2", "7"], ["-2", "-1/3"]]).trace(), "1/6")
        let diagonal = (0..<6).map { i in (0..<6).map { j in i == j ? String(i + 1) : "0" } }
        XCTAssertEqual(try ExactMatrix(rows: diagonal).trace(), "21")
        XCTAssertThrowsError(try ExactMatrix(rows: [["1", "2"]]).trace()) {
            XCTAssertEqual($0 as? ExactMatrix.Failure, .requiresSquareMatrix)
        }
        XCTAssertThrowsError(try ExactMatrix(rows: [["9223372036854775807", "0"], ["0", "1"]]).trace())
    }
    func testExactInversePivotingAndSingularity() throws {
        XCTAssertEqual(try ExactMatrix(rows: [["1/2"]]).inverted().rows, [["2"]])
        let matrix = try ExactMatrix(rows: [["0", "2"], ["3", "4"]])
        let inverse = try matrix.inverted()
        XCTAssertEqual(inverse.rows, [["-2/3", "1/3"], ["1/2", "0"]])
        XCTAssertEqual(try inverse.multiplied(by: matrix).rows, [["1", "0"], ["0", "1"]])
        let identity = (0..<6).map { i in (0..<6).map { j in i == j ? "1" : "0" } }
        XCTAssertEqual(try ExactMatrix(rows: identity).inverted().rows, identity)
        XCTAssertThrowsError(try ExactMatrix(rows: [["1", "2"], ["2", "4"]]).inverted()) { XCTAssertEqual($0 as? ExactMatrix.Failure, .singular) }
        XCTAssertThrowsError(try ExactMatrix(rows: [["1", "2"]]).inverted()) { XCTAssertEqual($0 as? ExactMatrix.Failure, .requiresSquareMatrix) }
    }
    func testDeterminantsWithPivotingSingularityAndFractions() throws {
        XCTAssertEqual(try ExactMatrix(rows: [["-2/3"]]).determinant(), "-2/3")
        XCTAssertEqual(try ExactMatrix(rows: [["0", "2"], ["3", "4"]]).determinant(), "-6")
        XCTAssertEqual(try ExactMatrix(rows: [["1/2", "1/3"], ["3/4", "2/5"]]).determinant(), "-1/20")
        XCTAssertEqual(try ExactMatrix(rows: [["1", "2", "3"], ["2", "4", "6"], ["1", "0", "1"]]).determinant(), "0")
        XCTAssertEqual(try ExactMatrix(rows: [["2", "1", "3"], ["0", "-1", "4"], ["5", "2", "0"]]).determinant(), "19")
        let diagonal = (0..<6).map { i in (0..<6).map { j in i == j ? String(i + 1) : "0" } }
        XCTAssertEqual(try ExactMatrix(rows: diagonal).determinant(), "720")
        XCTAssertThrowsError(try ExactMatrix(rows: [["1", "2"]]).determinant()) { XCTAssertEqual($0 as? ExactMatrix.Failure, .requiresSquareMatrix) }
        XCTAssertThrowsError(try ExactMatrix(rows: [["9223372036854775807", "0"], ["0", "2"]]).determinant())
    }

    func testTwoByTwoDeterminantsAgainstDirectFormula() throws {
        for a in -2...2 { for b in -2...2 { for c in -2...2 { for d in -2...2 {
            let matrix = try ExactMatrix(rows: [[String(a), String(b)], [String(c), String(d)]])
            XCTAssertEqual(try matrix.determinant(), String(a * d - b * c), "\(a),\(b),\(c),\(d)")
        } } } }
    }
    func testRectangularMultiplicationAndExactAddition() throws {
        let a = try ExactMatrix(rows: [["1/2", "2", "-1"], [".25", "0", "3"]])
        let b = try ExactMatrix(rows: [["2", "1"], ["-1", "1/2"], ["3", "0"]])
        XCTAssertEqual(try a.multiplied(by: b).rows, [["-4", "3/2"], ["19/2", "1/4"]])
        XCTAssertEqual(try a.adding(a).rows, [["1", "4", "-2"], ["1/2", "0", "6"]])
        XCTAssertEqual(try a.subtracting(a).rows, [["0", "0", "0"], ["0", "0", "0"]])
        XCTAssertEqual(try a.scaled(by: "-1/2").rows, [["-1/4", "-1", "1/2"], ["-1/8", "0", "-3/2"]])
        XCTAssertEqual(try a.scaled(by: "0").rows, [["0", "0", "0"], ["0", "0", "0"]])
        XCTAssertThrowsError(try a.scaled(by: "1/0"))
        XCTAssertEqual(try a.transposed().rows, [["1/2", "1/4"], ["2", "0"], ["-1", "3"]])
        XCTAssertEqual(try a.transposed().transposed(), a)
    }

    func testSixBySixIdentityAndDimensionFailures() throws {
        let rows = (0..<6).map { i in (0..<6).map { j in String(i * 6 + j - 10) } }
        let identity = (0..<6).map { i in (0..<6).map { j in i == j ? "1" : "0" } }
        let a = try ExactMatrix(rows: rows)
        let unit = try ExactMatrix(rows: identity)
        XCTAssertEqual(try a.multiplied(by: unit), a)
        XCTAssertEqual(try unit.multiplied(by: a), a)
        let column = try ExactMatrix(rows: [["1"], ["2"]])
        XCTAssertThrowsError(try a.adding(column)) { XCTAssertEqual($0 as? ExactMatrix.Failure, .incompatibleDimensions) }
        XCTAssertThrowsError(try a.subtracting(column)) { XCTAssertEqual($0 as? ExactMatrix.Failure, .incompatibleDimensions) }
        XCTAssertThrowsError(try a.multiplied(by: column)) { XCTAssertEqual($0 as? ExactMatrix.Failure, .incompatibleDimensions) }
        for invalid: [[String]] in [[], [[]], [["1"], ["1", "2"]], Array(repeating: ["0"], count: 7), [Array(repeating: "0", count: 7)]] {
            XCTAssertThrowsError(try ExactMatrix(rows: invalid)) { XCTAssertEqual($0 as? ExactMatrix.Failure, .invalidDimensions) }
        }
        XCTAssertThrowsError(try ExactMatrix(rows: [["1/0"]]))
        XCTAssertThrowsError(try ExactMatrix(rows: [["x"]]))
    }

    func testOverflowDoesNotReturnAnApproximation() throws {
        let a = try ExactMatrix(rows: [["9223372036854775807"]])
        XCTAssertThrowsError(try a.adding(a))
        XCTAssertThrowsError(try a.multiplied(by: a))
        XCTAssertEqual(a.rows, [["9223372036854775807"]])
    }
}
