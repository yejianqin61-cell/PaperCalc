import XCTest
@testable import MathEditorCore

final class CalculusInputLimitsTests: XCTestCase {
    private func inputs(_ body: [FormulaNode]) -> [EditorSnapshot] {
        [
            EditorSnapshot(expression: [.sum(lower: [.variable("k"), .operatorSymbol("="), .number("1")], upper: [.number("2")], body: body)], cursor: Cursor()),
            EditorSnapshot(expression: [.integral(lower: [.number("0")], upper: [.number("1")], body: body, variable: "x")], cursor: Cursor())
        ]
    }

    func testWholeTreeBudgetsRejectLargeAndDeepInputs() {
        var deep: FormulaNode = .number("1")
        for _ in 0..<33 { deep = .paren([deep], close: .real) }
        for body in [Array(repeating: FormulaNode.number("1"), count: 512), [deep], [.number(String(repeating: "1", count: 129))]] {
            let snapshots = inputs(body)
            XCTAssertThrowsError(try FiniteSum.evaluate(snapshots[0])) { XCTAssertEqual($0 as? ExactCalculation.Failure, .outOfRange) }
            XCTAssertThrowsError(try PolynomialIntegral.evaluate(snapshots[1])) { XCTAssertEqual($0 as? ExactCalculation.Failure, .outOfRange) }
        }
    }

    func testCancelledTasksStopBeforeEvaluation() async throws {
        let snapshots = inputs([.number("1")])
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            XCTAssertThrowsError(try FiniteSum.evaluate(snapshots[0])) { XCTAssertTrue($0 is CancellationError) }
            XCTAssertThrowsError(try PolynomialIntegral.evaluate(snapshots[1])) { XCTAssertTrue($0 is CancellationError) }
        }
        try await task.value
    }
}
