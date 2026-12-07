import XCTest
@testable import MathEditorCore

final class ExponentialLogIdentitySimplifierTests: XCTestCase {
    private let x = FormulaNode.variable("x")
    private func exp(_ body: [FormulaNode]) -> FormulaNode { .power([.variable("e")], body) }
    private func ln(_ body: [FormulaNode], close: CloseState = .real) -> FormulaNode { .function("ln", body, close: close) }
    private func snapshot(_ nodes: [FormulaNode]) -> EditorSnapshot { EditorSnapshot(expression: nodes, cursor: Cursor()) }
    func testLogarithmDomainIsPreservedForPowerArguments() throws {
        XCTAssertEqual(try ExponentialLogIdentitySimplifier.simplify(snapshot([exp([ln([x])])])), "x；x > 0")
        XCTAssertEqual(try ExponentialLogIdentitySimplifier.simplify(snapshot([exp([.log(base: nil, argument: [x])])])), "x；x > 0")
        XCTAssertEqual(try ExponentialLogIdentitySimplifier.simplify(snapshot([.log(base: nil, argument: [exp([x])])])), "x")
        for n in 2...5 {
            let polynomial = FormulaNode.power([x], [.number(String(n))])
            let expected = "x^\(n)；" + (n.isMultiple(of: 2) ? "x ≠ 0" : "x > 0")
            XCTAssertEqual(try ExponentialLogIdentitySimplifier.simplify(snapshot([exp([ln([polynomial])])])), expected)
        }
    }
    func testPositiveDomainLogarithmIdentities() throws {
        let reciprocal = FormulaNode.fraction([.number("1")], [x])
        let square = FormulaNode.power([x], [.number("2")])
        XCTAssertEqual(try ExponentialLogIdentitySimplifier.simplify(snapshot([ln([x]), .operatorSymbol("+"), ln([reciprocal])])), "0；x > 0")
        XCTAssertEqual(try ExponentialLogIdentitySimplifier.simplify(snapshot([ln([reciprocal]), .operatorSymbol("+"), ln([x])])), "0；x > 0")
        XCTAssertEqual(try ExponentialLogIdentitySimplifier.simplify(snapshot([ln([x]), .operatorSymbol("+"), ln([x])])), "(2)×ln(x)；x > 0")
        XCTAssertEqual(try ExponentialLogIdentitySimplifier.simplify(snapshot([ln([square]), .operatorSymbol("-"), .number("2"), .operatorSymbol("*"), ln([x])])), "0；x > 0")
        XCTAssertEqual(try ExponentialLogIdentitySimplifier.simplify(snapshot([exp([.number("2"), .operatorSymbol("*"), ln([x])])])), "x^2；x > 0")
        XCTAssertThrowsError(try ExponentialLogIdentitySimplifier.simplify(snapshot([ln([square]), .operatorSymbol("-"), .number("3"), ln([x])])))
        XCTAssertThrowsError(try ExponentialLogIdentitySimplifier.simplify(snapshot([ln([x]), .operatorSymbol("+"), ln([x], close: .ghost)])))
        XCTAssertThrowsError(try ExponentialLogIdentitySimplifier.simplify(snapshot([ln([x]), .operatorSymbol("+"), .log(base: [.number("10")], argument: [x])])))
        XCTAssertThrowsError(try ExponentialLogIdentitySimplifier.simplify(snapshot([exp([.number("2"), ln([reciprocal])])])))
    }
    func testGloballyValidRealIdentities() throws {
        let positive = exp([x]), negative = exp([.operatorSymbol("-"), x])
        XCTAssertEqual(try ExponentialLogIdentitySimplifier.simplify(snapshot([ln([positive])])), "x")
        XCTAssertEqual(try ExponentialLogIdentitySimplifier.simplify(snapshot([ln([negative])])), "-x")
        XCTAssertEqual(try ExponentialLogIdentitySimplifier.simplify(snapshot([positive, .operatorSymbol("*"), negative])), "1")
        XCTAssertEqual(try ExponentialLogIdentitySimplifier.simplify(snapshot([ln([positive]), .operatorSymbol("+"), ln([negative])])), "0")
    }
    func testRejectsUndefinedOrUnmatchedStructures() {
        let undefined: [FormulaNode] = [.fraction([.number("1")], [x])]
        XCTAssertThrowsError(try ExponentialLogIdentitySimplifier.simplify(snapshot([exp([ln(undefined)])])))
        XCTAssertThrowsError(try ExponentialLogIdentitySimplifier.simplify(snapshot([exp([ln([x], close: .ghost)])])))
        XCTAssertThrowsError(try ExponentialLogIdentitySimplifier.simplify(snapshot([exp([x]), .operatorSymbol("*"), exp([x])])))
        XCTAssertThrowsError(try ExponentialLogIdentitySimplifier.simplify(snapshot([exp([ln([.power([x], [.operatorSymbol("-"), .number("1")])])])])))
    }
    func testCancellationStops() async {
        let input = snapshot([exp([ln([x])])])
        let task = Task { withUnsafeCurrentTask { $0?.cancel() }; return try ExponentialLogIdentitySimplifier.simplify(input) }
        do { _ = try await task.value; XCTFail("expected cancellation") }
        catch is CancellationError { }
        catch { XCTFail("unexpected error: \(error)") }
    }
}
