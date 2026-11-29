import XCTest
@testable import MathSolverCore

final class SymEnginePolynomialSolverTests: XCTestCase {
    func testFactorsIntoTwoRealRoots() throws {
        let roots = try SymEnginePolynomialSolver.solveRealPolynomial("x**2 - 5*x + 6", variable: "x")
        XCTAssertEqual(Set(roots), Set(["2", "3"]))
    }
}
