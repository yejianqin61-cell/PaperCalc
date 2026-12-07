import XCTest
@testable import MathEditorCore

final class CubicEquationRequestTests: XCTestCase {
    func testRationalFactorReferencesAndRadicalOrdering() throws {
        let x = FormulaNode.variable("x")
        func linear(_ numerator: Int, _ denominator: Int) -> FormulaNode {
            .paren([.number(String(denominator)), x, .operatorSymbol(numerator < 0 ? "+" : "-"), .number(String(abs(numerator)))], close: .real)
        }
        func gcd(_ lhs: Int, _ rhs: Int) -> Int { var a = lhs, b = rhs; while b != 0 { (a, b) = (b, a % b) }; return a }
        let positive = FormulaNode.paren([.power([x], [.number("2")]), .operatorSymbol("+"), .number("1")], close: .real)
        var count = 0
        for denominator in 2...6 {
            for numerator in -5...5 where numerator != 0 && gcd(abs(numerator), denominator) == 1 {
                let snapshot = EditorSnapshot(expression: [linear(numerator, denominator), positive, .operatorSymbol("="), .number("0")], cursor: Cursor())
                let request = try CubicEquationRequest.compile(snapshot)
                let expected = "\(numerator)/\(denominator)"
                XCTAssertEqual(request.roots, [expected])
                XCTAssertEqual(try request.verifiedResult(roots: ["\(numerator * 2)/\(denominator * 2)"]), "x = \(expected)")
                count += 1
            }
        }
        XCTAssertEqual(count, 32)
        let radical = FormulaNode.paren([.power([x], [.number("2")]), .operatorSymbol("-"), .number("2")], close: .real)
        let references: [(Int, Int, [String])] = [
            (7, 5, ["-sqrt(2)", "7/5", "sqrt(2)"]),
            (10, 7, ["-sqrt(2)", "sqrt(2)", "10/7"]),
            (-7, 5, ["-sqrt(2)", "-7/5", "sqrt(2)"]),
            (-10, 7, ["-10/7", "-sqrt(2)", "sqrt(2)"])
        ]
        for (numerator, denominator, expected) in references {
            let snapshot = EditorSnapshot(expression: [linear(numerator, denominator), radical, .operatorSymbol("="), .number("0")], cursor: Cursor())
            let request = try CubicEquationRequest.compile(snapshot)
            XCTAssertEqual(request.roots, expected)
            XCTAssertEqual(try request.verifiedResult(roots: expected.reversed()), "x = " + expected.joined(separator: ", "))
        }
    }
    func testBoundedRationalFactorRootsAndRadicals() throws {
        let x = FormulaNode.variable("x")
        func linear(_ multiplier: String) -> FormulaNode {
            .paren([.number(multiplier), x, .operatorSymbol("-"), .number("1")], close: .real)
        }
        let rational = EditorSnapshot(expression: [linear("2"), linear("3"), linear("4"), .operatorSymbol("="), .number("0")], cursor: Cursor())
        let request = try CubicEquationRequest.compile(rational)
        XCTAssertEqual(request.roots, ["1/4", "1/3", "1/2"])
        XCTAssertEqual(try request.verifiedResult(roots: ["1/2", "1/4", "1/3"]), "x = 1/4, 1/3, 1/2")
        let repeated = EditorSnapshot(expression: [.power([linear("2")], [.number("3")]), .operatorSymbol("="), .number("0")], cursor: Cursor())
        XCTAssertEqual(try CubicEquationRequest.compile(repeated).roots, ["1/2"])
        let outside = EditorSnapshot(expression: [linear("11"), linear("13"), linear("17"), .operatorSymbol("="), .number("0")], cursor: Cursor())
        XCTAssertThrowsError(try CubicEquationRequest.compile(outside))
        let noReal = FormulaNode.paren([.power([x], [.number("2")]), .operatorSymbol("+"), .number("1")], close: .real)
        let single = try CubicEquationRequest.compile(EditorSnapshot(expression: [linear("2"), noReal, .operatorSymbol("="), .number("0")], cursor: Cursor()))
        XCTAssertEqual(single.roots, ["1/2"])
        let radical = FormulaNode.paren([.power([x], [.number("2")]), .operatorSymbol("-"), .number("2")], close: .real)
        let mixed = try CubicEquationRequest.compile(EditorSnapshot(expression: [linear("2"), radical, .operatorSymbol("="), .number("0")], cursor: Cursor()))
        XCTAssertEqual(mixed.roots, ["-sqrt(2)", "1/2", "sqrt(2)"])
        XCTAssertEqual(try mixed.verifiedResult(roots: ["1/2", "sqrt(2)", "-sqrt(2)"]), "x = -sqrt(2), 1/2, sqrt(2)")
        XCTAssertThrowsError(try mixed.verifiedResult(roots: ["1/2", "sqrt(2)", "sqrt(2)"]))
        let negativeOutside = FormulaNode.paren([.number("2"), x, .operatorSymbol("+"), .number("3")], close: .real)
        let negative = try CubicEquationRequest.compile(EditorSnapshot(expression: [negativeOutside, radical, .operatorSymbol("="), .number("0")], cursor: Cursor()))
        XCTAssertEqual(negative.roots, ["-3/2", "-sqrt(2)", "sqrt(2)"])
        XCTAssertEqual(try negative.verifiedResult(roots: ["sqrt(2)", "-3/2", "-sqrt(2)"]), "x = -3/2, -sqrt(2), sqrt(2)")
    }
    func testPrescreenRejectsUnsafeScaling() {
        XCTAssertEqual(CubicEquationRequest.integerPrescreenCoefficients(["1/2", "-1/3", "0", "2"]), [3, -2, 0, 12])
        XCTAssertNil(CubicEquationRequest.integerPrescreenCoefficients(["1/3037000500", "1/3037000501"]))
        XCTAssertNil(CubicEquationRequest.integerPrescreenCoefficients(["9223372036854775807", "1/2"]))
        XCTAssertEqual(CubicEquationRequest.integerPrescreenCoefficients(["-9223372036854775808"]), [Int64.min])
    }
    func testConstructedIntegerAndRationalCoefficientReferences() throws {
        let x = FormulaNode.variable("x")
        func factor(_ root: Int) -> FormulaNode {
            root == 0 ? x : .paren([x, .operatorSymbol(root > 0 ? "-" : "+"), .number(String(abs(root)))], close: .real)
        }
        for a in -3...3 {
            for b in a...3 {
                for c in b...3 {
                    let snapshot = EditorSnapshot(expression: [factor(a), factor(b), factor(c), .operatorSymbol("="), .number("0")], cursor: Cursor())
                    let request = try CubicEquationRequest.compile(snapshot)
                    XCTAssertEqual(request.roots, Array(Set([a, b, c])).sorted().map(String.init), "\(a), \(b), \(c)")
                }
            }
        }
        let half = FormulaNode.fraction([.number("1")], [.number("2")])
        let scaled = EditorSnapshot(expression: [half, factor(1), factor(2), factor(3), .operatorSymbol("="), .number("0")], cursor: Cursor())
        XCTAssertEqual(try CubicEquationRequest.compile(scaled).roots, ["1", "2", "3"])
        for denominator in [2, 3, 7] {
            let scale = FormulaNode.fraction([.number("1")], [.number(String(denominator))])
            for a in -2...2 {
                for b in a...2 {
                    for c in b...2 {
                        let nodes: [FormulaNode] = [scale, factor(a), factor(b), factor(c), .operatorSymbol("="), .number("0")]
                        let request = try CubicEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
                        XCTAssertEqual(request.roots, Array(Set([a, b, c])).sorted().map(String.init), "\(a), \(b), \(c), denominator \(denominator)")
                    }
                }
            }
        }
        func fraction(_ denominator: String) -> FormulaNode { .fraction([.number("1")], [.number(denominator)]) }
        let mixed = FormulaNode.paren([fraction("2"), .power([x], [.number("2")]), .operatorSymbol("+"), fraction("3"), x, .operatorSymbol("+"), fraction("6")], close: .real)
        let mixedSnapshot = EditorSnapshot(expression: [factor(1), mixed, .operatorSymbol("="), .number("0")], cursor: Cursor())
        XCTAssertEqual(try CubicEquationRequest.compile(mixedSnapshot).roots, ["1"])
    }

    func testCancelledCompilationDoesNotBecomeUnsupported() async throws {
        let x = FormulaNode.variable("x")
        let snapshot = EditorSnapshot(expression: [.power([x], [.number("3")]), .operatorSymbol("-"), x, .operatorSymbol("-"), .number("1"), .operatorSymbol("="), .number("0")], cursor: Cursor())
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try CubicEquationRequest.compile(snapshot)
        }
        do { _ = try await task.value; XCTFail("cancelled compilation unexpectedly succeeded") }
        catch is CancellationError { }
        catch { XCTFail("expected cancellation, got \(error)") }
    }
    func testRationalRootsAndBackendVerification() throws {
        let x = FormulaNode.variable("x")
        func factor(_ value: String) -> FormulaNode { .paren([x, .operatorSymbol("-"), .number(value)], close: .real) }
        let snapshot = EditorSnapshot(expression: [factor("1"), factor("2"), factor("3"), .operatorSymbol("="), .number("0")], cursor: Cursor())
        let request = try CubicEquationRequest.compile(snapshot)
        XCTAssertEqual(request.roots, ["1", "2", "3"])
        XCTAssertTrue(request.steps.contains { $0.contains("精确除法") && $0.contains("x − (1)") })
        XCTAssertTrue(request.steps.last?.contains("x = 1, 2, 3") == true)
        XCTAssertEqual(try request.verifiedResult(roots: ["3", "2/2", "2"]), "x = 1, 2, 3")
        XCTAssertThrowsError(try request.verifiedResult(roots: ["1", "2"]))
        XCTAssertThrowsError(try request.verifiedResult(roots: ["1", "1", "3"]))
        XCTAssertThrowsError(try request.verifiedResult(roots: ["1", "2", "sqrt(9)"]))
        let half = FormulaNode.paren([.number("2"), x, .operatorSymbol("-"), .number("1")], close: .real)
        let negative = FormulaNode.paren([x, .operatorSymbol("+"), .number("1")], close: .real)
        let rational = EditorSnapshot(expression: [negative, half, factor("2"), .operatorSymbol("="), .number("0")], cursor: Cursor())
        let rationalRequest = try CubicEquationRequest.compile(rational)
        XCTAssertEqual(rationalRequest.roots, ["-1", "1/2", "2"])
        XCTAssertEqual(try rationalRequest.verifiedResult(roots: ["2", "-1", "1/2"]), "x = -1, 1/2, 2")
    }

    func testRepeatedAndSingleRealRoot() throws {
        let x = FormulaNode.variable("x")
        let cube = FormulaNode.power([x], [.number("3")])
        let single = EditorSnapshot(expression: [cube, .operatorSymbol("+"), x, .operatorSymbol("="), .number("0")], cursor: Cursor())
        let singleRequest = try CubicEquationRequest.compile(single)
        XCTAssertEqual(singleRequest.roots, ["0"])
        XCTAssertTrue(singleRequest.steps.contains { $0.contains("对二次因式") && $0.contains("没有实数解") })
        XCTAssertTrue(singleRequest.steps.last?.contains("x = 0") == true)
        let repeated = EditorSnapshot(expression: [.power([.paren([x, .operatorSymbol("-"), .number("1")], close: .real)], [.number("3")]), .operatorSymbol("="), .number("0")], cursor: Cursor())
        XCTAssertEqual(try CubicEquationRequest.compile(repeated).roots, ["1"])
        let irrational = EditorSnapshot(expression: [cube, .operatorSymbol("-"), .number("2"), x, .operatorSymbol("="), .number("0")], cursor: Cursor())
        let radical = try CubicEquationRequest.compile(irrational)
        XCTAssertEqual(radical.roots, ["-sqrt(2)", "0", "sqrt(2)"])
        XCTAssertTrue(radical.steps.last?.contains("x = -sqrt(2), 0, sqrt(2)") == true)
        XCTAssertEqual(try radical.verifiedResult(roots: ["sqrt(2)", "0", "-sqrt(2)"]), "x = -sqrt(2), 0, sqrt(2)")
        XCTAssertThrowsError(try radical.verifiedResult(roots: ["sqrt(2)", "0", "sqrt(2)"]))
        XCTAssertThrowsError(try radical.verifiedResult(roots: ["sqrt(3)", "0", "-sqrt(3)"]))
        let factor = FormulaNode.paren([x, .operatorSymbol("-"), .number("2")], close: .real)
        let quadratic = FormulaNode.paren([.power([x], [.number("2")]), .operatorSymbol("-"), .number("2")], close: .real)
        let outside = try CubicEquationRequest.compile(EditorSnapshot(expression: [factor, quadratic, .operatorSymbol("="), .number("0")], cursor: Cursor()))
        XCTAssertEqual(outside.roots, ["-sqrt(2)", "sqrt(2)", "2"])
        XCTAssertEqual(try outside.verifiedResult(roots: ["2", "-sqrt(2)", "sqrt(2)"]), "x = -sqrt(2), sqrt(2), 2")
        let negativeFactor = FormulaNode.paren([x, .operatorSymbol("+"), .number("2")], close: .real)
        let negativeOutside = try CubicEquationRequest.compile(EditorSnapshot(expression: [negativeFactor, quadratic, .operatorSymbol("="), .number("0")], cursor: Cursor()))
        XCTAssertEqual(negativeOutside.roots, ["-2", "-sqrt(2)", "sqrt(2)"])
        let fractionalQuadratic = FormulaNode.paren([.number("2"), .power([x], [.number("2")]), .operatorSymbol("-"), .number("1")], close: .real)
        let positiveFactor = FormulaNode.paren([x, .operatorSymbol("-"), .number("1")], close: .real)
        let fractional = try CubicEquationRequest.compile(EditorSnapshot(expression: [positiveFactor, fractionalQuadratic, .operatorSymbol("="), .number("0")], cursor: Cursor()))
        XCTAssertEqual(fractional.roots, ["-1/2*sqrt(2)", "1/2*sqrt(2)", "1"])
        XCTAssertEqual(try fractional.verifiedResult(roots: ["1", "(1/2)*sqrt(2)", "(-1/2)*sqrt(2)"]), "x = -1/2*sqrt(2), 1/2*sqrt(2), 1")
        let incomplete = EditorSnapshot(expression: [.paren([cube], close: .ghost), .operatorSymbol("="), .number("0")], cursor: Cursor())
        XCTAssertThrowsError(try CubicEquationRequest.compile(incomplete))
    }
}
