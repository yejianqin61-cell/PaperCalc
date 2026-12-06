import Foundation
import XCTest
@testable import MathEditorCore

final class BracketedRootSolverTests: XCTestCase {
    func testContinuousRootsAndEndpoint() {
        let result = BracketedRootSolver.solve(lower: 0, upper: 2, intervalTolerance: 1e-10, residualTolerance: 1e-10) { $0 * $0 - 2 }
        guard case let .root(value, residual) = result else { return XCTFail("\(result)") }
        XCTAssertEqual(value, 2.0.squareRoot(), accuracy: 1e-10)
        XCTAssertLessThanOrEqual(residual, 1e-10)
        XCTAssertEqual(BracketedRootSolver.solve(lower: 0, upper: 2, intervalTolerance: 1e-8, residualTolerance: 1e-8) { $0 - 2 }, .root(value: 2, residual: 0))
    }
    func testUnbracketedIsNotReportedAsNoRoot() {
        let result = BracketedRootSolver.solve(lower: -2, upper: 2, intervalTolerance: 1e-8, residualTolerance: 1e-8) { $0 * $0 }
        XCTAssertEqual(result, .notBracketed)
    }
    func testDiscontinuityAndIterationLimit() {
        XCTAssertEqual(BracketedRootSolver.solve(lower: -1, upper: 1, intervalTolerance: 1e-8, residualTolerance: 1e-8) { 1 / $0 }, .nonFiniteValue)
        XCTAssertEqual(BracketedRootSolver.solve(lower: -1, upper: 2, intervalTolerance: 1e-8, residualTolerance: 1e-8, maxIterations: 10) { 1 / $0 }, .notConverged)
        XCTAssertEqual(BracketedRootSolver.solve(lower: 0, upper: 2, intervalTolerance: 1e-15, residualTolerance: 1e-15, maxIterations: 1) { $0 * $0 - 2 }, .notConverged)
    }
    func testInvalidInputAndLargeEndpoints() {
        XCTAssertEqual(BracketedRootSolver.solve(lower: 2, upper: 1, intervalTolerance: 1e-8, residualTolerance: 1e-8) { $0 }, .invalidInput)
        XCTAssertEqual(BracketedRootSolver.solve(lower: 0, upper: .infinity, intervalTolerance: 1e-8, residualTolerance: 1e-8) { $0 }, .invalidInput)
        XCTAssertEqual(BracketedRootSolver.solve(lower: -Double.greatestFiniteMagnitude, upper: Double.greatestFiniteMagnitude, intervalTolerance: 1, residualTolerance: 1) { $0 }, .root(value: 0, residual: 0))
    }
}
