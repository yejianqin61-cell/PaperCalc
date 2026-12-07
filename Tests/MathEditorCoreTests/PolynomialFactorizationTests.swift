import XCTest
@testable import MathEditorCore

final class PolynomialFactorizationTests: XCTestCase {
    func testRepeatedBoundedFactorExtraction() throws {
        let x = FormulaNode.variable("x")
        func power(_ n: Int) -> FormulaNode { .power([x], [.number(String(n))]) }
        func input(_ nodes: [FormulaNode]) -> EditorSnapshot { EditorSnapshot(expression: nodes, cursor: Cursor()) }
        let cubic: [FormulaNode] = [power(3), .operatorSymbol("-"), .number("6"), power(2), .operatorSymbol("+"), .number("11"), x, .operatorSymbol("-"), .number("6")]
        XCTAssertEqual(try PolynomialFactorization.factor(input(cubic)), "(x - 1)×(x - 2)×((1)×x + (-3))")
        XCTAssertEqual(try PolynomialFactorization.factor(input([power(4), .operatorSymbol("-"), .number("1")])), "(x - 1)×(x + 1)×((1)×x^2 + (1))")
        XCTAssertEqual(try PolynomialFactorization.factor(input([power(3), .operatorSymbol("-"), .number("1")])), "(x - 1)×((1)×x^2 + (1)×x + (1))")
    }
    func testBoundedSophieGermainIdentity() throws {
        let x = FormulaNode.variable("x")
        let fourth = FormulaNode.power([x], [.number("4")])
        func input(_ nodes: [FormulaNode]) -> EditorSnapshot { EditorSnapshot(expression: nodes, cursor: Cursor()) }
        XCTAssertEqual(try PolynomialFactorization.factor(input([fourth, .operatorSymbol("+"), .number("4")])), "(x^2 - (2)×x + 2)×(x^2 + (2)×x + 2)")
        XCTAssertEqual(try PolynomialFactorization.factor(input([fourth, .operatorSymbol("+"), .number("64")])), "(x^2 - (4)×x + 8)×(x^2 + (4)×x + 8)")
        XCTAssertThrowsError(try PolynomialFactorization.factor(input([fourth, .operatorSymbol("+"), .number("5")])))
        XCTAssertThrowsError(try PolynomialFactorization.factor(input([fourth, .operatorSymbol("+"), .number("334084")]))) // 4×17⁴, outside bound
        let undefined = FormulaNode.fraction([.number("1")], [.number("0")])
        XCTAssertThrowsError(try PolynomialFactorization.factor(input([fourth, .operatorSymbol("+"), .number("4"), .operatorSymbol("+"), .number("0"), .operatorSymbol("*"), undefined])))
    }
    func testCandidateOverflowDoesNotHideLaterRoot() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let nodes: [FormulaNode] = [.number("9223372036854775807"), square, .operatorSymbol("+"), .number("9223372036854775806"), x, .operatorSymbol("-"), .number("1")]
        let snapshot = EditorSnapshot(expression: nodes, cursor: Cursor())
        XCTAssertEqual(try PolynomialFactorization.factor(snapshot), "(x + 1)×((9223372036854775807)×x + (-1))")
        let noRoot: [FormulaNode] = [.number("9223372036854775807"), square, .operatorSymbol("+"), .number("9223372036854775807"), x, .operatorSymbol("+"), .number("1")]
        XCTAssertThrowsError(try PolynomialFactorization.factor(EditorSnapshot(expression: noRoot, cursor: Cursor()))) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .outOfRange)
        }
    }
    func testHigherDegreeFactorizationAndBounds() throws {
        let x = FormulaNode.variable("x")
        func power(_ n: Int) -> FormulaNode { .power([x], [.number(String(n))]) }
        func factor(_ nodes: [FormulaNode]) throws -> String {
            try PolynomialFactorization.factor(EditorSnapshot(expression: nodes, cursor: Cursor()))
        }
        XCTAssertEqual(try factor([power(3), .operatorSymbol("-"), .number("1")]), "(x - 1)×((1)×x^2 + (1)×x + (1))")
        XCTAssertEqual(try factor([power(3)]), "(x)×(x)×((1)×x + (0))")
        let cancelled: [FormulaNode] = [power(3), .operatorSymbol("-"), power(3), .operatorSymbol("+"), power(2), .operatorSymbol("-"), .number("1")]
        XCTAssertEqual(try factor(cancelled), "(x - 1)×((1)×x + (1))")
        XCTAssertEqual(try QuadraticFactorization.factor(EditorSnapshot(expression: cancelled, cursor: Cursor())), "(x - 1)×((1)×x + (1))")
        XCTAssertThrowsError(try factor([power(3), .operatorSymbol("-"), power(3), .operatorSymbol("+"), x]))
        XCTAssertThrowsError(try factor([power(3), .operatorSymbol("-"), power(3)]))
        XCTAssertEqual(try factor([.number("2"), power(3), .operatorSymbol("-"), power(2), .operatorSymbol("+"), .number("2"), x, .operatorSymbol("-"), .number("1")]), "(x - (1/2))×((2)×x^2 + (2))")
        XCTAssertThrowsError(try factor([power(3), .operatorSymbol("-"), .number("2")]))
        XCTAssertThrowsError(try factor([power(17), .operatorSymbol("-"), .number("1")]))
        XCTAssertThrowsError(try factor([x, .operatorSymbol("+"), .number("1")]))
    }
}
