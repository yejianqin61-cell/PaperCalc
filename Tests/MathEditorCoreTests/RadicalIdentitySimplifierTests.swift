import XCTest
@testable import MathEditorCore

final class RadicalIdentitySimplifierTests: XCTestCase {
    private let x = FormulaNode.variable("x")
    private func snapshot(_ node: FormulaNode) -> EditorSnapshot { EditorSnapshot(expression: [node], cursor: Cursor()) }
    private func power(_ n: String) -> FormulaNode { .power([x], [.number(n)]) }
    private func root(_ body: [FormulaNode]) -> FormulaNode { .radical(index: nil, radicand: body) }
    func testSquareRootPreservesSignsAndDomains() throws {
        XCTAssertEqual(try RadicalIdentitySimplifier.simplify(snapshot(root([power("2")]))), "|x|")
        XCTAssertEqual(try RadicalIdentitySimplifier.simplify(snapshot(root([.number("4"), power("2")]))), "2×|x|")
        XCTAssertEqual(try RadicalIdentitySimplifier.simplify(snapshot(root([.number("16"), power("4")]))), "4×x^2")
        XCTAssertEqual(try RadicalIdentitySimplifier.simplify(snapshot(.power([root([x])], [.number("2")]))), "x；x ≥ 0")
        XCTAssertEqual(try RadicalIdentitySimplifier.simplify(snapshot(root([power("6")]))), "|x|^3")
    }
    func testAbsoluteIdentitiesAndUnsupportedInputs() throws {
        XCTAssertEqual(try RadicalIdentitySimplifier.simplify(snapshot(.power([.abs([x], close: .real)], [.number("2")]))), "x^2")
        XCTAssertEqual(try RadicalIdentitySimplifier.simplify(snapshot(.abs([.operatorSymbol("-"), x], close: .real))), "|x|")
        XCTAssertEqual(try RadicalIdentitySimplifier.simplify(snapshot(.abs([power("2")], close: .real))), "x^2")
        XCTAssertThrowsError(try RadicalIdentitySimplifier.simplify(snapshot(root([power("3")]))))
        XCTAssertThrowsError(try RadicalIdentitySimplifier.simplify(snapshot(root([.number("2"), power("2")]))))
        XCTAssertThrowsError(try RadicalIdentitySimplifier.simplify(snapshot(.abs([power("2")], close: .ghost))))
        XCTAssertThrowsError(try RadicalIdentitySimplifier.simplify(snapshot(root([.fraction([.number("1")], [x])]))))
    }
    func testCancellationStops() async {
        let input = snapshot(root([power("2")]))
        let task = Task { withUnsafeCurrentTask { $0?.cancel() }; return try RadicalIdentitySimplifier.simplify(input) }
        do { _ = try await task.value; XCTFail("expected cancellation") }
        catch is CancellationError { }
        catch { XCTFail("unexpected error: \(error)") }
    }
}
