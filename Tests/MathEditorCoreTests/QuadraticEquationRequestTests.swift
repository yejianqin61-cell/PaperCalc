import XCTest
@testable import MathEditorCore

final class QuadraticEquationRequestTests: XCTestCase {
    func testExactRationalRootsAndNoRealRoots() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let cases: [([FormulaNode], [String], String)] = [
            ([square, .operatorSymbol("-"), .number("5"), x, .operatorSymbol("+"), .number("6"), .operatorSymbol("="), .number("0")], ["2", "3"], "x = 2, 3"),
            ([square, .operatorSymbol("-"), .number("2"), x, .operatorSymbol("+"), .number("1"), .operatorSymbol("="), .number("0")], ["1"], "x = 1"),
            ([square, .operatorSymbol("+"), .number("1"), .operatorSymbol("="), .number("0")], [], "无实数解"),
            ([.number("4"), square, .operatorSymbol("="), .number("1")], ["-1/2", "1/2"], "x = -1/2, 1/2")
        ]
        for (nodes, expected, display) in cases {
            let request = try QuadraticEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertEqual(request.roots, expected)
            XCTAssertEqual(try request.verifiedResult(roots: expected.reversed()), display)
            XCTAssertThrowsError(try request.verifiedResult(roots: ["999"]))
        }
    }
    func testRootsAreOrderedNumerically() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let cases: [([FormulaNode], [String])] = [
            ([square, .operatorSymbol("-"), .number("12"), x, .operatorSymbol("+"), .number("20"), .operatorSymbol("="), .number("0")], ["2", "10"]),
            ([square, .operatorSymbol("+"), .number("12"), x, .operatorSymbol("+"), .number("20"), .operatorSymbol("="), .number("0")], ["-10", "-2"]),
            ([.number("6"), square, .operatorSymbol("-"), .number("5"), x, .operatorSymbol("+"), .number("1"), .operatorSymbol("="), .number("0")], ["1/3", "1/2"])
        ]
        for (nodes, expected) in cases {
            let request = try QuadraticEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertEqual(request.roots, expected)
            XCTAssertEqual(try request.verifiedResult(roots: expected.reversed()), "x = " + expected.joined(separator: ", "))
        }
    }
    func testExplanationUsesExactDiscriminantForEachRootClass() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let cases: [([FormulaNode], String, String)] = [
            ([square, .operatorSymbol("="), .number("4")], "Δ = b² − 4ac = 16", "x = -2, 2"),
            ([square, .operatorSymbol("-"), .number("2"), x, .operatorSymbol("+"), .number("1"), .operatorSymbol("="), .number("0")], "Δ = b² − 4ac = 0", "唯一实根 x = 1"),
            ([square, .operatorSymbol("+"), .number("1"), .operatorSymbol("="), .number("0")], "Δ = b² − 4ac = -4", "没有实数解")
        ]
        for (nodes, discriminant, conclusion) in cases {
            let request = try QuadraticEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertTrue(request.steps.contains { $0.contains(discriminant) })
            XCTAssertTrue(request.steps.contains { $0.contains(conclusion) })
        }
    }
    func testSquareFreeIrrationalRootsAreVerified() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        for n in [2, 3, 5, 6, 7, 10, 30, 997] {
            let nodes: [FormulaNode] = [square, .operatorSymbol("="), .number(String(n))]
            let request = try QuadraticEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertEqual(request.roots, ["-sqrt(\(n))", "sqrt(\(n))"])
            XCTAssertEqual(try request.verifiedResult(roots: request.roots.reversed()), "x = -sqrt(\(n)), sqrt(\(n))")
            XCTAssertThrowsError(try request.verifiedResult(roots: ["sqrt(\(n))"]))
        }
        let scaled: [FormulaNode] = [.number("3"), square, .operatorSymbol("="), .number("6")]
        XCTAssertEqual(try QuadraticEquationRequest.compile(EditorSnapshot(expression: scaled, cursor: Cursor())).roots, ["-sqrt(2)", "sqrt(2)"])
        let shifted: [FormulaNode] = [square, .operatorSymbol("+"), x, .operatorSymbol("-"), .number("1"), .operatorSymbol("="), .number("0")]
        XCTAssertThrowsError(try QuadraticEquationRequest.compile(EditorSnapshot(expression: shifted, cursor: Cursor())))
    }
    func testRationalRadicandsAndCertificates() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let cases: [(Int, Int, String, [String])] = [
            (2, 1, "1/2*sqrt(2)", ["(-1/2)*sqrt(2)", "(1/2)*sqrt(2)"]),
            (3, 2, "1/3*sqrt(6)", ["(-1/3)*sqrt(2)*sqrt(3)", "(1/3)*sqrt(2)*sqrt(3)"]),
            (8, 3, "1/4*sqrt(6)", ["(-1/8)*sqrt(3)*sqrt(8)", "(1/8)*sqrt(3)*sqrt(8)"]),
            (5, 8, "2/5*sqrt(10)", ["(-1/5)*sqrt(5)*sqrt(8)", "(1/5)*sqrt(5)*sqrt(8)"])
        ]
        for (a, c, magnitude, backend) in cases {
            let snapshot = EditorSnapshot(expression: [.number(String(a)), square, .operatorSymbol("="), .number(String(c))], cursor: Cursor())
            let request = try QuadraticEquationRequest.compile(snapshot)
            XCTAssertEqual(request.roots, ["-" + magnitude, magnitude])
            XCTAssertEqual(try request.verifiedResult(roots: backend), "x = -\(magnitude), \(magnitude)")
            XCTAssertThrowsError(try request.verifiedResult(roots: [backend[1], backend[1]]))
            XCTAssertThrowsError(try request.verifiedResult(roots: ["-sqrt(999)", "sqrt(999)"]))
            XCTAssertThrowsError(try request.verifiedResult(roots: ["-I*sqrt(2)", "I*sqrt(2)"]))
        }
    }
    func testRadicalExplanationShowsReductionAndVerification() throws {
        let square = FormulaNode.power([.variable("x")], [.number("2")])
        let cases: [(Int, Int, String, String)] = [
            (2, 1, "1/2", "1/2*sqrt(2)"),
            (-5, -8, "8/5", "2/5*sqrt(10)"),
            (1, 8, "8", "2*sqrt(2)")
        ]
        for (a, right, ratio, magnitude) in cases {
            func signed(_ value: Int) -> [FormulaNode] {
                (value < 0 ? [.operatorSymbol("-")] : []) + [.number(String(abs(value)))]
            }
            let request = try QuadraticEquationRequest.compile(EditorSnapshot(expression: signed(a) + [square, .operatorSymbol("=")] + signed(right), cursor: Cursor()))
            XCTAssertTrue(request.steps.contains { $0.contains("x² = \(ratio)") })
            XCTAssertTrue(request.steps.contains { $0.contains("x = -\(magnitude), \(magnitude)") })
            XCTAssertTrue(request.steps.contains { $0.contains("两个根的平方均为 \(ratio)") && $0.contains("= 0") })
        }
    }
    func testIrrationalRootsExtractSquareFactors() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        for (n, magnitude) in [(8, "2*sqrt(2)"), (12, "2*sqrt(3)"), (18, "3*sqrt(2)"), (72, "6*sqrt(2)"), (1000, "10*sqrt(10)")] {
            let nodes: [FormulaNode] = [square, .operatorSymbol("="), .number(String(n))]
            let request = try QuadraticEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertEqual(request.roots, ["-" + magnitude, magnitude])
            XCTAssertEqual(try request.verifiedResult(roots: request.roots.reversed()), "x = -\(magnitude), \(magnitude)")
            XCTAssertEqual(try request.verifiedResult(roots: ["sqrt(\(n))", "-sqrt(\(n))"]), "x = -\(magnitude), \(magnitude)")
            XCTAssertThrowsError(try request.verifiedResult(roots: ["sqrt(\(n))"]))
        }
    }
    func testConstructedIntegerRoots() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        for first in -5...5 {
            for second in -5...5 {
                let linear = -(first + second)
                let constant = first * second
                let nodes: [FormulaNode] = [square, .operatorSymbol(linear < 0 ? "-" : "+"), .number(String(abs(linear))), x, .operatorSymbol(constant < 0 ? "-" : "+"), .number(String(abs(constant))), .operatorSymbol("="), .number("0")]
                let request = try QuadraticEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
                let expected = Array(Set([first, second])).sorted().map(String.init)
                XCTAssertEqual(request.roots, expected, "roots \(first), \(second)")
            }
        }
    }
    func testRejectsUnverifiedOrInvalidCases() {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let examples: [[FormulaNode]] = [
            [square, .operatorSymbol("="), .number("1001")],
            [.power([x], [.number("3")]), .operatorSymbol("="), .number("1")],
            [.fraction([.number("1")], [x]), .operatorSymbol("="), square],
            [.paren([square], close: .ghost), .operatorSymbol("="), .number("1")],
            [x, .operatorSymbol("="), .number("1")]
        ]
        for nodes in examples { XCTAssertThrowsError(try QuadraticEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))) }
    }
}
