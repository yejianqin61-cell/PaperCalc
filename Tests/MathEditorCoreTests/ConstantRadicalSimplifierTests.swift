import XCTest
@testable import MathEditorCore

final class ConstantRadicalSimplifierTests: XCTestCase {
    private func root(_ n: String, degree: Int = 2) -> FormulaNode { .radical(index: degree == 2 ? nil : [.number(String(degree))], radicand: [.number(n)]) }
    private func snapshot(_ nodes: [FormulaNode]) -> EditorSnapshot { EditorSnapshot(expression: nodes, cursor: Cursor()) }
    func testCASReferences() throws {
        XCTAssertEqual(try ConstantRadicalSimplifier.simplify(snapshot([root("8")])), "(2)×sqrt(2)")
        XCTAssertEqual(try ConstantRadicalSimplifier.simplify(snapshot([root("12"), .operatorSymbol("+"), root("27")])), "(5)×sqrt(3)")
        XCTAssertEqual(try ConstantRadicalSimplifier.simplify(snapshot([.fraction([root("50")], [root("2")])])), "5")
        XCTAssertEqual(try ConstantRadicalSimplifier.simplify(snapshot([root("54", degree: 3)])), "(3)×cbrt(2)")
    }
    func testZeroFractionAndUnsupportedForms() throws {
        XCTAssertEqual(try ConstantRadicalSimplifier.simplify(snapshot([root("0")])), "0")
        XCTAssertEqual(try ConstantRadicalSimplifier.simplify(snapshot([root("2"), .operatorSymbol("/"), root("8")])), "1/2")
        XCTAssertEqual(try ConstantRadicalSimplifier.simplify(snapshot([root("2"), .operatorSymbol("/"), root("3")])), "(1/3)×sqrt(6)")
        XCTAssertThrowsError(try ConstantRadicalSimplifier.simplify(snapshot([root("2"), .operatorSymbol("/"), root("0")]))) { XCTAssertEqual($0 as? ExactCalculation.Failure, .divisionByZero) }
        XCTAssertThrowsError(try ConstantRadicalSimplifier.simplify(snapshot([root("2"), .operatorSymbol("+"), root("3")])))
        XCTAssertThrowsError(try ConstantRadicalSimplifier.simplify(snapshot([root("100001")])))
        XCTAssertThrowsError(try ConstantRadicalSimplifier.simplify(snapshot([.radical(index: nil, radicand: [.variable("x")])])))
    }
    func testCancellationStops() async {
        let input = snapshot([root("8")])
        let task = Task { withUnsafeCurrentTask { $0?.cancel() }; return try ConstantRadicalSimplifier.simplify(input) }
        do { _ = try await task.value; XCTFail("expected cancellation") }
        catch is CancellationError { }
        catch { XCTFail("unexpected error: \(error)") }
    }
}
