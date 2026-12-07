import XCTest
@testable import MathEditorCore

final class TrigonometricIdentitySimplifierTests: XCTestCase {
    private func function(_ name: String, _ argument: [FormulaNode], close: CloseState = .real) -> FormulaNode {
        .function(name, argument, close: close)
    }
    private func square(_ node: FormulaNode) -> FormulaNode { .power([node], [.number("2")]) }
    private func snapshot(_ nodes: [FormulaNode]) -> EditorSnapshot { EditorSnapshot(expression: nodes, cursor: Cursor()) }
    func testCASIdentityExamples() throws {
        for n in 1...5 {
            let argument: [FormulaNode] = [.number(String(n)), .variable("x")]
            let sine = square(function("sin", argument)), cosine = square(function("cos", argument))
            XCTAssertEqual(try TrigonometricIdentitySimplifier.simplify(snapshot([sine, .operatorSymbol("+"), cosine])), "1")
            XCTAssertEqual(try TrigonometricIdentitySimplifier.simplify(snapshot([cosine, .operatorSymbol("+"), sine])), "1")
            if n <= 4 {
                let doubled: [FormulaNode] = [.number(String(2*n)), .variable("x")]
                XCTAssertEqual(try TrigonometricIdentitySimplifier.simplify(snapshot([function("cos", doubled), .operatorSymbol("+"), .number("2"), sine])), "1")
                XCTAssertEqual(try TrigonometricIdentitySimplifier.simplify(snapshot([function("cos", doubled), .operatorSymbol("+"), .number("2"), .operatorSymbol("*"), sine])), "1")
            }
        }
    }
    func testDoubleAngleProductAndDifference() throws {
        let argument: [FormulaNode] = [.variable("x"), .operatorSymbol("+"), .number("1")]
        let sine = function("sin", argument), cosine = function("cos", argument)
        XCTAssertEqual(try TrigonometricIdentitySimplifier.simplify(snapshot([sine, .operatorSymbol("*"), cosine])), "(1/2)×sin((2)×x + 2)")
        XCTAssertEqual(try TrigonometricIdentitySimplifier.simplify(snapshot([cosine, .operatorSymbol("*"), sine])), "(1/2)×sin((2)×x + 2)")
        XCTAssertEqual(try TrigonometricIdentitySimplifier.simplify(snapshot([square(cosine), .operatorSymbol("-"), square(sine)])), "cos((2)×x + 2)")
        let other = function("sin", [.variable("x")])
        XCTAssertThrowsError(try TrigonometricIdentitySimplifier.simplify(snapshot([sine, .operatorSymbol("*"), function("cos", [.variable("x")])])))
        XCTAssertThrowsError(try TrigonometricIdentitySimplifier.simplify(snapshot([square(other), .operatorSymbol("-"), square(function("cos", [.variable("x")]))])))
    }
    func testDoubleAngleChecksTheOffsetExactly() throws {
        let sine: [FormulaNode] = [.variable("x"), .operatorSymbol("+"), .number("1")]
        let valid: [FormulaNode] = [.number("2"), .variable("x"), .operatorSymbol("+"), .number("2")]
        let invalid: [FormulaNode] = [.number("2"), .variable("x"), .operatorSymbol("+"), .number("1")]
        let tail: [FormulaNode] = [.operatorSymbol("+"), .number("2"), square(function("sin", sine))]
        XCTAssertEqual(try TrigonometricIdentitySimplifier.simplify(snapshot([function("cos", valid)] + tail)), "1")
        XCTAssertThrowsError(try TrigonometricIdentitySimplifier.simplify(snapshot([function("cos", invalid)] + tail)))
    }
    func testNonEquivalentOrUndefinedArgumentsAreRejected() {
        let x: [FormulaNode] = [.variable("x")]
        let twoX: [FormulaNode] = [.number("2"), .variable("x")]
        XCTAssertThrowsError(try TrigonometricIdentitySimplifier.simplify(snapshot([square(function("sin", x)), .operatorSymbol("+"), square(function("cos", twoX))])))
        XCTAssertThrowsError(try TrigonometricIdentitySimplifier.simplify(snapshot([function("cos", x), .operatorSymbol("+"), .number("2"), square(function("sin", x))])))
        let divided: [FormulaNode] = [.fraction([.number("1")], [.variable("x")])]
        XCTAssertThrowsError(try TrigonometricIdentitySimplifier.simplify(snapshot([square(function("sin", divided)), .operatorSymbol("+"), square(function("cos", divided))])))
        XCTAssertThrowsError(try TrigonometricIdentitySimplifier.simplify(snapshot([square(function("sin", x, close: .ghost)), .operatorSymbol("+"), square(function("cos", x, close: .ghost))])))
    }
    func testCancellationStops() async {
        let x: [FormulaNode] = [.variable("x")]
        let input = snapshot([square(function("sin", x)), .operatorSymbol("+"), square(function("cos", x))])
        let task = Task { withUnsafeCurrentTask { $0?.cancel() }; return try TrigonometricIdentitySimplifier.simplify(input) }
        do { _ = try await task.value; XCTFail("expected cancellation") }
        catch is CancellationError { }
        catch { XCTFail("unexpected error: \(error)") }
    }
}
