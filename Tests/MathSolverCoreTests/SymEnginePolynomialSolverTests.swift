import Foundation
import XCTest
import MathEditorCore
import SymEngineBridge
@testable import MathSolverCore

final class SymEnginePolynomialSolverTests: XCTestCase {
    func testBridgeRejectsInvalidInputsAndClearsOutput() {
        func check(_ expression: String?, _ variable: String?, file: StaticString = #filePath, line: UInt = #line) {
            var output = [CChar](repeating: 42, count: 16)
            let status = output.withUnsafeMutableBufferPointer { buffer in
                func invoke(_ expressionPointer: UnsafePointer<CChar>?, _ variablePointer: UnsafePointer<CChar>?) -> Int32 {
                    papercalc_solve_real_polynomial(expressionPointer, variablePointer, buffer.baseAddress, buffer.count)
                }
                if let expression, let variable {
                    return expression.withCString { e in variable.withCString { v in invoke(e, v) } }
                }
                if let expression { return expression.withCString { invoke($0, nil) } }
                if let variable { return variable.withCString { invoke(nil, $0) } }
                return invoke(nil, nil)
            }
            XCTAssertEqual(status, -2, file: file, line: line)
            XCTAssertEqual(output[0], 0, file: file, line: line)
        }
        check(nil, "x")
        check("x", nil)
        check("", "x")
        check("x", "")
        check("x", "x+y")
        check("x", "1x")
        check("x", String(repeating: "a", count: 129))
        check(String(repeating: "1", count: 8193), "x")
    }
    func testVerifiedIntegerRootCubicFallback() throws {
        XCTAssertEqual(Set(try SymEnginePolynomialSolver.solveRealPolynomial("(x-1)*(x-2)*(x-3)")), Set(["1", "2", "3"]))
        XCTAssertEqual(Set(try SymEnginePolynomialSolver.solveRealPolynomial("(x-1)**2*(x+2)")), Set(["1", "-2"]))
        XCTAssertEqual(try SymEnginePolynomialSolver.solveRealPolynomial("(x-3)*(x**2+1)"), ["3"])
        XCTAssertThrowsError(try SymEnginePolynomialSolver.solveRealPolynomial("x**3-x-1"))
        XCTAssertThrowsError(try SymEnginePolynomialSolver.solveRealPolynomial("(x-101)*(x**2-2)"))
        var output = [CChar](repeating: 42, count: 2)
        let status = output.withUnsafeMutableBufferPointer { buffer in
            "(x-1)*(x-2)*(x-3)".withCString { expression in
                "x".withCString { variable in
                    papercalc_solve_real_polynomial(expression, variable, buffer.baseAddress!, buffer.count)
                }
            }
        }
        XCTAssertEqual(status, -1)
        XCTAssertEqual(output[0], 0)
    }
    func testVerifiedRationalRootCubicFallback() throws {
        XCTAssertEqual(Set(try SymEnginePolynomialSolver.solveRealPolynomial("(2*x-1)*(3*x-1)*(4*x-1)")), Set(["1/2", "1/3", "1/4"]))
        XCTAssertEqual(try SymEnginePolynomialSolver.solveRealPolynomial("(2*x-1)*(x**2+1)"), ["1/2"])
        XCTAssertEqual(Set(try SymEnginePolynomialSolver.solveRealPolynomial("(2*x-1)*(x**2-2)")), Set(["1/2", "-sqrt(2)", "sqrt(2)"]))
    }
    func testFractionLinearReferencesMatchRealKernel() throws {
        struct Reference: Decodable {
            struct Case: Decodable { let a, b, n, d, c, q: Int; let expected: String }
            let schema: String
            let cases: [Case]
        }
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let reference = try JSONDecoder().decode(Reference.self, from: Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/fraction-linear-equation-reference.json")))
        XCTAssertEqual(reference.schema, "papercalc.fraction-linear-reference/1")
        var count = 0
        for (index, item) in reference.cases.enumerated() where item.expected != "all" && item.expected != "none" {
            let expression = "((\(item.a))*x+(\(item.b)))/(\(item.n))-((\(item.d))*x+(\(item.c)))/(\(item.q))"
            XCTAssertEqual(try SymEnginePolynomialSolver.solveRealPolynomial(expression), [item.expected], "case \(index)")
            count += 1
        }
        XCTAssertEqual(count, 180)
    }
    func testScaledLinearReferencesMatchRealKernel() throws {
        struct Reference: Decodable {
            struct Case: Decodable { let m, a, b, d, c: Int; let expected: String }
            let schema: String
            let cases: [Case]
        }
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let reference = try JSONDecoder().decode(Reference.self, from: Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/scaled-linear-equation-reference.json")))
        XCTAssertEqual(reference.schema, "papercalc.scaled-linear-reference/1")
        var count = 0
        for (index, item) in reference.cases.enumerated() where item.expected != "all" && item.expected != "none" {
            let expression = "(\(item.m))*((\(item.a))*x+(\(item.b)))-((\(item.d))*x+(\(item.c)))"
            XCTAssertEqual(try SymEnginePolynomialSolver.solveRealPolynomial(expression), [item.expected], "case \(index)")
            count += 1
        }
        XCTAssertEqual(count, 180)
    }
    func testHundredthsIndependentReferencesMatchRealKernel() throws {
        struct Case: Decodable {
            let a, b, d, c: Int
            let expected: String
        }
        struct Reference: Decodable {
            let schema: String
            let cases: [Case]
        }
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let filenames = ["hundredths-equation-reference.json", "wide-hundredths-equation-reference.json", "four-digit-hundredths-equation-reference.json"]
        let references = try filenames.map { name in
            try JSONDecoder().decode(Reference.self, from: Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/" + name)))
        }
        for reference in references { XCTAssertEqual(reference.schema, "papercalc.hundredths-equation-reference/1") }
        var count = 0
        for (index, item) in references.flatMap(\.cases).enumerated() where item.expected != "all" && item.expected != "none" {
            // The common denominator 100 cancels on both sides of the equation.
            let polynomial = "((\(item.a)*x)+(\(item.b))-((\(item.d)*x)+(\(item.c))))"
            let roots = try SymEnginePolynomialSolver.solveRealPolynomial(polynomial)
            XCTAssertEqual(roots, [item.expected], "case \(index)")
            count += 1
        }
        XCTAssertEqual(count, 1124)
    }
    func testTenthsEquationsMatchRealKernel() throws {
        for a in 1...9 {
            for b in 0...9 {
                for c in 0...9 {
                    let nodes: [FormulaNode] = [.number("0.\(a)"), .variable("x"), .operatorSymbol("+"), .number("0.\(b)"), .operatorSymbol("="), .number("0.\(c)")]
                    let request = try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
                    XCTAssertEqual(try request.verifiedResult(roots: SymEnginePolynomialSolver.solveRealPolynomial(request.expression)), "x = \(request.root)")
                }
            }
        }
        let implicit: [FormulaNode] = [.variable("x"), .operatorSymbol("+"), .number("0.5"), .operatorSymbol("="), .number("1")]
        let request = try LinearEquationRequest.compile(EditorSnapshot(expression: implicit, cursor: Cursor()))
        XCTAssertEqual(try request.verifiedResult(roots: SymEnginePolynomialSolver.solveRealPolynomial(request.expression)), "x = 1/2")
    }
    func testScalarLeftEquationsMatchRealKernel() throws {
        for a in -3...3 {
            for b in -2...2 {
                for c in -3...3 {
                    let scalar: [FormulaNode] = c < 0 ? [.operatorSymbol("-"), .number(String(-c))] : [.number(String(c))]
                    let sign: [FormulaNode] = a < 0 ? [.operatorSymbol("-")] : []
                    let nodes = scalar + [.operatorSymbol("=")] + sign + [.number(String(abs(a))), .variable("x"), .operatorSymbol(b < 0 ? "-" : "+"), .number(String(abs(b)))]
                    let snapshot = EditorSnapshot(expression: nodes, cursor: Cursor())
                    if a == 0 {
                        XCTAssertEqual(try DegenerateLinearEquation.classify(snapshot).result, b == c ? "无穷多解" : "无解")
                    } else {
                        let request = try LinearEquationRequest.compile(snapshot)
                        XCTAssertEqual(try request.verifiedResult(roots: SymEnginePolynomialSolver.solveRealPolynomial(request.expression)), "x = \(request.root)")
                    }
                }
            }
        }
    }
    func testLeftConstantFirstMatchesRealKernel() throws {
        for a in -3...3 {
            for d in -3...3 {
                for b in -2...2 {
                    for c in 0...2 {
                        let leftSign: [FormulaNode] = b < 0 ? [.operatorSymbol("-")] : []
                        let rightSign: [FormulaNode] = d < 0 ? [.operatorSymbol("-")] : []
                        let nodes = leftSign + [.number(String(abs(b))), .operatorSymbol(a < 0 ? "-" : "+"), .number(String(abs(a))), .variable("x"), .operatorSymbol("=")] + rightSign + [.number(String(abs(d))), .variable("x"), .operatorSymbol("+"), .number(String(c))]
                        let snapshot = EditorSnapshot(expression: nodes, cursor: Cursor())
                        if a == d {
                            XCTAssertEqual(try DegenerateLinearEquation.classify(snapshot).result, b == c ? "无穷多解" : "无解")
                        } else {
                            let request = try LinearEquationRequest.compile(snapshot)
                            XCTAssertEqual(try request.verifiedResult(roots: SymEnginePolynomialSolver.solveRealPolynomial(request.expression)), "x = \(request.root)")
                        }
                    }
                }
            }
        }
    }
    func testRightConstantFirstMatchesRealKernel() throws {
        func leftTerm(_ value: Int) -> [FormulaNode] {
            (value < 0 ? [.operatorSymbol("-")] : []) + [.number(String(abs(value))), .variable("x")]
        }
        for a in -3...3 {
            for d in -3...3 {
                for b in 0...2 {
                    for c in 0...2 {
                        let nodes = leftTerm(a) + [.operatorSymbol("+"), .number(String(b)), .operatorSymbol("="), .number(String(c)), .operatorSymbol(d < 0 ? "-" : "+"), .number(String(abs(d))), .variable("x")]
                        let snapshot = EditorSnapshot(expression: nodes, cursor: Cursor())
                        if a == d {
                            XCTAssertEqual(try DegenerateLinearEquation.classify(snapshot).result, b == c ? "无穷多解" : "无解")
                        } else {
                            let request = try LinearEquationRequest.compile(snapshot)
                            XCTAssertEqual(try request.verifiedResult(roots: SymEnginePolynomialSolver.solveRealPolynomial(request.expression)), "x = \(request.root)")
                        }
                    }
                }
            }
        }
    }
    func testQuadraticReferencesMatchRealKernel() throws {
        struct Reference: Decodable {
            struct Case: Decodable { let a, b, c: Int; let roots: [String] }
            let schema: String
            let cases: [Case]
        }
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let reference = try JSONDecoder().decode(Reference.self, from: Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/quadratic-rational-reference.json")))
        XCTAssertEqual(reference.schema, "papercalc.quadratic-rational-reference/1")
        XCTAssertEqual(reference.cases.count, 300)
        for (index, item) in reference.cases.enumerated() {
            let expression = "((\(item.a))*x**2+(\(item.b))*x+(\(item.c)))"
            let roots = try SymEnginePolynomialSolver.solveRealPolynomial(expression)
            XCTAssertEqual(roots.count, item.roots.count, "case \(index)")
            XCTAssertEqual(Set(roots), Set(item.roots), "case \(index)")
        }
    }
    func testAllBoundedIntegerRadicalsMatchRealKernel() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        var count = 0
        for n in 2...1000 {
            let integerRoot = Int(Double(n).squareRoot())
            if integerRoot * integerRoot == n { continue }
            for scale in [-3, 1, 7] {
                let sign: [FormulaNode] = scale < 0 ? [.operatorSymbol("-")] : []
                let right: [FormulaNode] = scale < 0 ? [.operatorSymbol("-"), .number(String(-scale * n))] : [.number(String(scale * n))]
                let snapshot = EditorSnapshot(expression: sign + [.number(String(abs(scale))), square, .operatorSymbol("=")] + right, cursor: Cursor())
                let request = try QuadraticEquationRequest.compile(snapshot)
                let roots = try SymEnginePolynomialSolver.solveRealPolynomial(request.expression)
                XCTAssertNoThrow(try request.verifiedResult(roots: roots), "n=\(n), scale=\(scale), expected \(request.roots), actual \(roots)")
                count += 1
            }
        }
        XCTAssertEqual(count, 2907)
    }
    func testBoundedRationalRadicalsMatchRealKernel() throws {
        func gcd(_ a: Int, _ b: Int) -> Int {
            var x = a, y = b
            while y != 0 { (x, y) = (y, x % y) }
            return x
        }
        let square = FormulaNode.power([.variable("x")], [.number("2")])
        var count = 0
        for q in 2...1000 {
            for p in 1...(1000 / q) where gcd(p, q) == 1 {
                let rootP = Int(Double(p).squareRoot()), rootQ = Int(Double(q).squareRoot())
                if rootP * rootP == p && rootQ * rootQ == q { continue }
                let snapshot = EditorSnapshot(expression: [.number(String(q)), square, .operatorSymbol("="), .number(String(p))], cursor: Cursor())
                let request = try QuadraticEquationRequest.compile(snapshot)
                let actual = try SymEnginePolynomialSolver.solveRealPolynomial(request.expression)
                XCTAssertNoThrow(try request.verifiedResult(roots: actual), "p=\(p), q=\(q), expected \(request.roots), actual \(actual)")
                count += 1
            }
        }
        XCTAssertEqual(count, 3927)
    }
    func testQuadraticRequestsMatchRealKernel() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        for nodes: [FormulaNode] in [
            [square, .operatorSymbol("="), .number("4")],
            [square, .operatorSymbol("="), .number("2")],
            [.number("2"), square, .operatorSymbol("="), .number("1")],
            [.number("3"), square, .operatorSymbol("="), .number("2")],
            [.number("8"), square, .operatorSymbol("="), .number("3")],
            [.number("5"), square, .operatorSymbol("="), .number("8")],
            [square, .operatorSymbol("="), .number("8")],
            [square, .operatorSymbol("="), .number("12")],
            [square, .operatorSymbol("="), .number("72")],
            [square, .operatorSymbol("="), .number("1000")],
            [.number("3"), square, .operatorSymbol("="), .number("6")],
            [square, .operatorSymbol("-"), .number("2"), x, .operatorSymbol("+"), .number("1"), .operatorSymbol("="), .number("0")],
            [square, .operatorSymbol("+"), .number("1"), .operatorSymbol("="), .number("0")],
            [.number("4"), square, .operatorSymbol("="), .number("1")]
        ] {
            let request = try QuadraticEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
            let roots = try SymEnginePolynomialSolver.solveRealPolynomial(request.expression)
            XCTAssertNoThrow(try request.verifiedResult(roots: roots), "expected \(request.roots), actual \(roots)")
        }
    }
    func testFourDigitLinearEquationsMatchRealKernel() throws {
        let cases: [([FormulaNode], String)] = [
            ([.number("9999"), .variable("x"), .operatorSymbol("="), .number("1")], "1/9999"),
            ([.paren([.number("0.5"), .variable("x")], close: .real), .operatorSymbol("="), .paren([.number("100")], close: .real)], "200"),
            ([.paren([.number("2"), .paren([.variable("x"), .operatorSymbol("+"), .number("1")], close: .real)], close: .real), .operatorSymbol("="), .number("6")], "2"),
            ([.variable("x"), .operatorSymbol("+"), .paren([.number("2"), .paren([.variable("x"), .operatorSymbol("+"), .number("1")], close: .real)], close: .real), .operatorSymbol("="), .number("8")], "2"),
            ([.number("2"), .paren([.variable("x"), .operatorSymbol("+"), .number("1")], close: .real), .operatorSymbol("="), .number("6")], "2"),
            ([.number("0.5"), .paren([.variable("x"), .operatorSymbol("+"), .number("1")], close: .real), .operatorSymbol("="), .number("2")], "3"),
            ([.variable("x"), .operatorSymbol("+"), .paren([.variable("x"), .operatorSymbol("/"), .number("2")], close: .real), .operatorSymbol("="), .number("3")], "2"),
            ([.fraction([.variable("x"), .operatorSymbol("+"), .number("1")], [.number("2")]), .operatorSymbol("="), .number("3")], "5"),
            ([.number("0.5"), .variable("x"), .operatorSymbol("="), .number("100")], "200"),
            ([.number("9999.99"), .variable("x"), .operatorSymbol("="), .number("1")], "100/999999"),
            ([.number("1200"), .variable("x"), .operatorSymbol("+"), .number("3400"), .operatorSymbol("="), .number("1000")], "-2"),
            ([.number("9999"), .operatorSymbol("="), .number("1000"), .variable("x"), .operatorSymbol("+"), .number("999")], "9"),
            ([.number("9999"), .variable("x"), .operatorSymbol("+"), .number("9999"), .operatorSymbol("="), .operatorSymbol("-"), .number("9999"), .variable("x"), .operatorSymbol("-"), .number("9999")], "-1")
        ]
        for (nodes, expected) in cases {
            let request = try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertEqual(request.root, expected)
            let roots = try SymEnginePolynomialSolver.solveRealPolynomial(request.expression)
            XCTAssertEqual(try request.verifiedResult(roots: roots), "x = \(expected)")
        }
    }
    func testTwoSidedEquationsMatchRealKernel() throws {
        func term(_ value: Int) -> [FormulaNode] {
            (value < 0 ? [.operatorSymbol("-")] : []) + [.number(String(abs(value))), .variable("x")]
        }
        for a in -3...3 {
            for d in -3...3 {
                for b in 0...2 {
                    for c in 0...2 {
                        let nodes = term(a) + [.operatorSymbol("+"), .number(String(b)), .operatorSymbol("=")] + term(d) + [.operatorSymbol("+"), .number(String(c))]
                        let snapshot = EditorSnapshot(expression: nodes, cursor: Cursor())
                        if a == d {
                            XCTAssertEqual(try DegenerateLinearEquation.classify(snapshot).result, b == c ? "无穷多解" : "无解")
                        } else {
                            let request = try LinearEquationRequest.compile(snapshot)
                            let roots = try SymEnginePolynomialSolver.solveRealPolynomial(request.expression)
                            XCTAssertEqual(try request.verifiedResult(roots: roots), "x = \(request.root)")
                        }
                    }
                }
            }
        }
    }
    func testTwoDigitLinearEquationsMatchRealKernel() throws {
        for a in [-99, -12, 12, 99] {
            for b in [0, 10, 99] {
                for c in [-99, -10, 0, 10, 99] {
                    for operation in ["+", "-"] {
                        for explicit in [false, true] {
                            let sign: [FormulaNode] = a < 0 ? [.operatorSymbol("-")] : []
                            let multiplication: [FormulaNode] = explicit ? [.operatorSymbol("*")] : []
                            let right: [FormulaNode] = c < 0 ? [.operatorSymbol("-"), .number(String(-c))] : [.number(String(c))]
                            let snapshot = EditorSnapshot(expression: sign + [.number(String(abs(a)))] + multiplication + [.variable("x"), .operatorSymbol(operation), .number(String(b)), .operatorSymbol("=")] + right, cursor: Cursor())
                            let request = try LinearEquationRequest.compile(snapshot)
                            XCTAssertEqual(try request.verifiedResult(roots: SymEnginePolynomialSolver.solveRealPolynomial(request.expression)), "x = \(request.root)")
                        }
                    }
                }
            }
        }
    }
    func testLinearEquationsWithoutConstantMatchRealKernel() throws {
        for a in -9...9 where a != 0 {
            for c in -9...9 {
                let sign: [FormulaNode] = a < 0 ? [.operatorSymbol("-")] : []
                let right: [FormulaNode] = c < 0 ? [.operatorSymbol("-"), .number(String(-c))] : [.number(String(c))]
                let coefficientForms: [[FormulaNode]] = abs(a) == 1 ? [[], [.number("1")], [.number("1"), .operatorSymbol("*")]] : [[.number(String(abs(a)))], [.number(String(abs(a))), .operatorSymbol("*")]]
                for coefficient in coefficientForms {
                    let snapshot = EditorSnapshot(expression: sign + coefficient + [.variable("x"), .operatorSymbol("=")] + right, cursor: Cursor())
                    let request = try LinearEquationRequest.compile(snapshot)
                    let roots = try SymEnginePolynomialSolver.solveRealPolynomial(request.expression)
                    XCTAssertEqual(try request.verifiedResult(roots: roots), "x = \(request.root)")
                }
            }
        }
    }
    func testLinearEquationRequestsMatchRealKernel() throws {
        for a in -9...9 where a != 0 {
            for b in 0...9 {
                for c in -9...9 {
                    for operation in ["+", "-"] {
                        for explicit in [false, true] {
                            let sign: [FormulaNode] = a < 0 ? [.operatorSymbol("-")] : []
                            let multiplication: [FormulaNode] = explicit ? [.operatorSymbol("*")] : []
                            let right: [FormulaNode] = c < 0 ? [.operatorSymbol("-"), .number(String(-c))] : [.number(String(c))]
                            let snapshot = EditorSnapshot(expression: sign + [.number(String(abs(a)))] + multiplication + [.variable("x"), .operatorSymbol(operation), .number(String(b)), .operatorSymbol("=")] + right, cursor: Cursor())
                            let request = try LinearEquationRequest.compile(snapshot)
                            let roots = try SymEnginePolynomialSolver.solveRealPolynomial(request.expression)
                            XCTAssertEqual(try request.verifiedResult(roots: roots), "x = \(request.root)")
                        }
                    }
                }
            }
        }
    }
    func testTwoDigitDecimalsMatchRealKernel() throws {
        for coefficient in ["10.00", "12.50", "99.99"] {
            for constant in ["0.01", "10", "99.99"] {
                let nodes: [FormulaNode] = [.number(coefficient), .variable("x"), .operatorSymbol("="), .number(constant)]
                let request = try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
                XCTAssertEqual(try request.verifiedResult(roots: SymEnginePolynomialSolver.solveRealPolynomial(request.expression)), "x = \(request.root)")
            }
        }
    }
    func testHundredthsEquationsMatchRealKernel() throws {
        func decimal(_ value: Int) -> String { "0." + (value < 10 ? "0" : "") + String(value) }
        for a in 1...9 {
            for b in [0, 25, 99] {
                for c in [0, 1, 9, 25, 99] {
                    let nodes: [FormulaNode] = [.number(decimal(a)), .variable("x"), .operatorSymbol("+"), .number(decimal(b)), .operatorSymbol("="), .number(decimal(c))]
                    let request = try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
                    XCTAssertEqual(try request.verifiedResult(roots: SymEnginePolynomialSolver.solveRealPolynomial(request.expression)), "x = \(request.root)")
                }
            }
        }
    }
    func testFactorsIntoTwoRealRoots() throws {
        let roots = try SymEnginePolynomialSolver.solveRealPolynomial("x**2 - 5*x + 6", variable: "x")
        XCTAssertEqual(Set(roots), Set(["2", "3"]))
    }

    func testRepeatedRootIsReportedOnce() throws {
        let roots = try SymEnginePolynomialSolver.solveRealPolynomial("x**2 - 2*x + 1", variable: "x")
        XCTAssertEqual(roots, ["1"])
    }

    func testNonRealRootsAreOmittedInRealMode() throws {
        for expression in ["x**2 + 1", "x**2 + 2", "4*x**2 + 3", "7*x**2 + 3"] {
            XCTAssertEqual(try SymEnginePolynomialSolver.solveRealPolynomial(expression, variable: "x"), [], expression)
        }
        let irrational = try SymEnginePolynomialSolver.solveRealPolynomial("x**2 - 2", variable: "x")
        XCTAssertEqual(Set(irrational), Set(["sqrt(2)", "-sqrt(2)"]))
        XCTAssertThrowsError(try SymEnginePolynomialSolver.solveRealPolynomial("x**2 - y", variable: "x"))
    }
}
