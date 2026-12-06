import XCTest
import MathEditorCore
@testable import MathSolverCore

final class SymEnginePolynomialSolverTests: XCTestCase {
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
    func testFactorsIntoTwoRealRoots() throws {
        let roots = try SymEnginePolynomialSolver.solveRealPolynomial("x**2 - 5*x + 6", variable: "x")
        XCTAssertEqual(Set(roots), Set(["2", "3"]))
    }

    func testRepeatedRootIsReportedOnce() throws {
        let roots = try SymEnginePolynomialSolver.solveRealPolynomial("x**2 - 2*x + 1", variable: "x")
        XCTAssertEqual(roots, ["1"])
    }

    func testNonRealRootsAreOmittedInRealMode() throws {
        let roots = try SymEnginePolynomialSolver.solveRealPolynomial("x**2 + 1", variable: "x")
        XCTAssertEqual(roots, [])
    }
}
