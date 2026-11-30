import XCTest
@testable import MathSolverCore

final class SymEnginePolynomialSolverTests: XCTestCase {
    func testFactorsIntoTwoRealRoots() throws {
        let roots = try SymEnginePolynomialSolver.solveRealPolynomial("x**2 - 5*x + 6", variable: "x")
        XCTAssertEqual(Set(roots), Set(["2", "3"]))
    }

    func testRepeatedRootIsReportedOnce() throws {
        let roots = try SymEnginePolynomialSolver.solveRealPolynomial("x**2 - 2*x + 1", variable: "x")
        XCTAssertEqual(roots, ["1"])
    }

    func testNonRealRootsAreOmittedInRealMode() throws {
        let roots = try SymEnginePolynomialSolver.solveRealPolynomial("x**2 + 1", variable: "x")
        XCTAssertEqual(roots, [])
    }
}
