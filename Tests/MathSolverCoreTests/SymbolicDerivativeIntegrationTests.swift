import Foundation
import XCTest
import MathEditorCore
@testable import MathSolverCore

final class SymbolicDerivativeIntegrationTests: XCTestCase {
    func testCancelledConstantDivisorMatchesRealKernel() throws {
        let x = FormulaNode.variable("x")
        let divisor: [FormulaNode] = [x, .operatorSymbol("-"), x, .operatorSymbol("+"), .number("2")]
        let cases: [[FormulaNode]] = [
            [.fraction([x], divisor)],
            [x, .operatorSymbol("/"), .paren(divisor, close: .real)]
        ]
        for nodes in cases {
            let coefficients = try PolynomialIntegral.coefficients(for: EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertEqual(coefficients, ["0", "1/2"])
            XCTAssertEqual(try SymEngineExpander.expand("((\(coefficients[1]))*x)-(x/(x-x+2))"), "0")
            let snapshot = EditorSnapshot(expression: nodes, cursor: Cursor())
            let expansion = try PolynomialExpansionRequest.compile(snapshot).expression
            XCTAssertEqual(try SymEngineExpander.expand("(\(expansion))-(x/2)"), "0")
            let derivative = EditorSnapshot(expression: [.derivative(variable: "x", body: nodes)], cursor: Cursor())
            XCTAssertEqual(try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(derivative, degrees: false).expression), "1/2")
        }
    }
    func testHigherDegreeFactorizationExpandsToInput() throws {
        let x = FormulaNode.variable("x")
        let cases: [[FormulaNode]] = [
            [.number("9223372036854775807"), .power([x], [.number("2")]), .operatorSymbol("+"), .number("9223372036854775806"), x, .operatorSymbol("-"), .number("1")],
            [.power([x], [.number("3")]), .operatorSymbol("-"), .number("1")],
            [.power([x], [.number("4")]), .operatorSymbol("-"), .number("1")],
            [.power([x], [.number("16")]), .operatorSymbol("-"), .number("1")],
            [.power([x], [.number("3")]), .operatorSymbol("-"), .power([x], [.number("3")]), .operatorSymbol("+"), .power([x], [.number("2")]), .operatorSymbol("-"), .number("1")],
            [.number("2"), .power([x], [.number("3")]), .operatorSymbol("-"), .number("1"), .operatorSymbol("*"), .power([x], [.number("2")]), .operatorSymbol("+"), .number("2"), x, .operatorSymbol("-"), .number("1")]
        ]
        for nodes in cases {
            let snapshot = EditorSnapshot(expression: nodes, cursor: Cursor())
            let result = try PolynomialFactorization.factor(snapshot).replacingOccurrences(of: "×", with: "*")
            let original = try PolynomialExpansionRequest.compile(snapshot).expression
            XCTAssertEqual(try SymEngineExpander.expand("(\(result))-(\(original))"), "0", result)
        }
    }
    func testThreeHundredQuadraticFactorizationsAgainstRealKernel() throws {
        let roots: [(Int, Int)] = [(-3, 1), (-2, 1), (-1, 1), (0, 1), (1, 1), (2, 1), (3, 1), (1, 2), (-1, 2), (1, 3)]
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        func fraction(_ numerator: Int, _ denominator: Int) -> FormulaNode {
            let signed: [FormulaNode] = (numerator < 0 ? [.operatorSymbol("-")] : []) + [.number(String(abs(numerator)))]
            return .fraction(signed, [.number(String(denominator))])
        }
        var durations: [Double] = []
        for (numerator, denominator) in roots {
            for a in 1...6 {
                for b in -2...2 {
                    // Expand (x - n/d)(a*x + b) independently into input coefficients.
                    let linear = b * denominator - a * numerator
                    let constant = -b * numerator
                    let nodes: [FormulaNode] = [.number(String(a)), square, .operatorSymbol("+"), fraction(linear, denominator), x, .operatorSymbol("+"), fraction(constant, denominator)]
                    let snapshot = EditorSnapshot(expression: nodes, cursor: Cursor())
                    let start = DispatchTime.now().uptimeNanoseconds
                    let factorized = try QuadraticFactorization.factor(snapshot)
                    durations.append(Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000)
                    let result = factorized.replacingOccurrences(of: "×", with: "*")
                    let expected = "(x-(\(numerator)/\(denominator)))*(\(a)*x+(\(b)))"
                    XCTAssertEqual(try SymEngineExpander.expand("(\(result))-(\(expected))"), "0", "root \(numerator)/\(denominator), a=\(a), b=\(b): \(result)")
                }
            }
        }
        XCTAssertEqual(durations.count, 300)
        let p95 = durations.sorted()[Int(ceil(Double(durations.count) * 0.95)) - 1]
        print("quadratic factorization corpus: \(durations.count) cases; factorization-only p95 \(p95) ms")
    }
    func testQuadraticFactorizationExpandsToInput() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let cases: [[FormulaNode]] = [
            [square, .operatorSymbol("-"), .number("1")],
            [.number("2"), square, .operatorSymbol("+"), .number("5"), x, .operatorSymbol("+"), .number("2")],
            [square, .operatorSymbol("-"), .number("32"), x, .operatorSymbol("+"), .number("256")],
            [.fraction([square], [.number("2")]), .operatorSymbol("-"), .number("2")],
            [.number("6"), square, .operatorSymbol("-"), .number("5"), x, .operatorSymbol("+"), .number("1")],
            [.number("64"), square, .operatorSymbol("-"), .number("16"), x, .operatorSymbol("+"), .number("1")],
            [.operatorSymbol("-"), square, .operatorSymbol("+"), .number("4")]
        ]
        for nodes in cases {
            let snapshot = EditorSnapshot(expression: nodes, cursor: Cursor())
            let factorized = try QuadraticFactorization.factor(snapshot).replacingOccurrences(of: "×", with: "*")
            let original = try PolynomialExpansionRequest.compile(snapshot).expression
            XCTAssertEqual(try SymEngineExpander.expand("(\(factorized))-(\(original))"), "0", factorized)
        }
    }
    func testThreeHundredLinearAntiderivativesAgainstRealKernel() throws {
        let x = FormulaNode.variable("x")
        var durations: [Double] = []
        var checked = 0
        for degrees in [false, true] {
            for name in ["exp", "sin", "cos", "sinh", "cosh"] {
                for slope in [-3, -1, 0, 1, 2] {
                    for offset in [-2, -1, 0, 1, 2, 3] {
                        func signed(_ value: Int) -> [FormulaNode] {
                            (value < 0 ? [.operatorSymbol("-")] : []) + [.number(String(abs(value)))]
                        }
                        let phase = signed(slope) + [x, .operatorSymbol("+")] + signed(offset)
                        let function: FormulaNode = name == "exp" ? .power([.variable("e")], phase) : .function(name, phase, close: .real)
                        let snapshot = EditorSnapshot(expression: [function], cursor: Cursor())
                        let start = DispatchTime.now().uptimeNanoseconds
                        let result = try PolynomialAntiderivative.integrate(snapshot, degrees: degrees)
                        durations.append(Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000)
                        let expression = String(result.dropLast(4)).replacingOccurrences(of: "×", with: "*")
                            .replacingOccurrences(of: "π", with: "pi").replacingOccurrences(of: "°", with: "*pi/180")
                            .replacingOccurrences(of: "e^", with: "E^")
                        let derivative = try SymEngineDifferentiator.differentiate(expression)
                        let request = EditorSnapshot(expression: [.derivative(variable: "x", body: [function])], cursor: Cursor())
                        let original = try SymbolicDerivativeRequest.compile(request, degrees: degrees).expression
                        XCTAssertEqual(try SymEngineExpander.expand("(\(derivative))-(\(original))"), "0", "\(name), a=\(slope), b=\(offset), degrees=\(degrees): \(result)")
                        checked += 1
                    }
                }
            }
        }
        XCTAssertEqual(checked, 300)
        let p95 = durations.sorted()[Int(ceil(Double(durations.count) * 0.95)) - 1]
        print("antiderivative corpus: \(checked) cases; integration-only p95 \(p95) ms")
    }
    func testAdditiveAntiderivativesMatchRealKernel() throws {
        let x = FormulaNode.variable("x")
        let sin = FormulaNode.function("sin", [x], close: .ghost)
        let cosh = FormulaNode.function("cosh", [.number("2"), x], close: .ghost)
        let exponential = FormulaNode.power([.variable("e")], [x])
        let square = FormulaNode.power([x], [.number("2")])
        let cancelled = FormulaNode.function("sin", [square, .operatorSymbol("-"), square, .operatorSymbol("+"), x], close: .real)
        let cases: [[FormulaNode]] = [
            [sin, .operatorSymbol("+"), x],
            [cancelled, .operatorSymbol("+"), x],
            [sin, .operatorSymbol("-"), cosh, .operatorSymbol("+"), exponential],
            [.operatorSymbol("-"), sin, .operatorSymbol("-"), .operatorSymbol("-"), cosh],
            [x, .operatorSymbol("-"), .paren([sin, .operatorSymbol("+"), cosh], close: .real)],
            [.operatorSymbol("-"), .paren([sin, .operatorSymbol("+"), exponential], close: .real)],
            [.number("2"), sin],
            [.fraction([.number("1")], [.number("2")]), .operatorSymbol("*"), cosh],
            [.operatorSymbol("-"), .number("3"), .paren([sin, .operatorSymbol("+"), exponential], close: .real)],
            [sin, .operatorSymbol("*"), .number("3")],
            [cosh, .operatorSymbol("/"), .number("2")],
            [.fraction([sin, .operatorSymbol("+"), exponential], [.fraction([.number("2")], [.number("3")])])],
            [.number("2"), .operatorSymbol("*"), sin, .operatorSymbol("/"), .number("3")],
            [cosh, .operatorSymbol("/"), .operatorSymbol("-"), .number("2"), .operatorSymbol("*"), .number("3")]
        ]
        for degrees in [false, true] {
            for nodes in cases {
                let snapshot = EditorSnapshot(expression: nodes, cursor: Cursor())
                let result = try PolynomialAntiderivative.integrate(snapshot, degrees: degrees)
                let expression = String(result.dropLast(4)).replacingOccurrences(of: "×", with: "*")
                    .replacingOccurrences(of: "π", with: "pi").replacingOccurrences(of: "°", with: "*pi/180")
                    .replacingOccurrences(of: "e^", with: "E^")
                let derivative = try SymEngineDifferentiator.differentiate(expression)
                let request = EditorSnapshot(expression: [.derivative(variable: "x", body: nodes)], cursor: Cursor())
                let original = try SymbolicDerivativeRequest.compile(request, degrees: degrees).expression
                XCTAssertEqual(try SymEngineExpander.expand("(\(derivative))-(\(original))"), "0", result)
            }
        }
    }
    func testTrigonometricAntiderivativesMatchRealKernel() throws {
        let x = FormulaNode.variable("x")
        let arguments: [[FormulaNode]] = [
            [x], [.number("2"), x, .operatorSymbol("+"), .number("1")],
            [.operatorSymbol("-"), x], [.number("30")], [.number("0")]
        ]
        for degrees in [false, true] {
            for name in ["sin", "cos", "sinh", "cosh"] {
                for argument in arguments {
                    let function = FormulaNode.function(name, argument, close: .ghost)
                    let snapshot = EditorSnapshot(expression: [function], cursor: Cursor())
                    let result = try PolynomialAntiderivative.integrate(snapshot, degrees: degrees)
                    let expression = String(result.dropLast(4))
                        .replacingOccurrences(of: "×", with: "*")
                        .replacingOccurrences(of: "π", with: "pi")
                        .replacingOccurrences(of: "°", with: "*pi/180")
                    let derivative = try SymEngineDifferentiator.differentiate(expression)
                    let request = EditorSnapshot(expression: [.derivative(variable: "x", body: [function])], cursor: Cursor())
                    let original = try SymbolicDerivativeRequest.compile(request, degrees: degrees).expression
                    XCTAssertEqual(try SymEngineExpander.expand("(\(derivative))-(\(original))"), "0", result)
                }
            }
        }
    }
    func testPolynomialAntiderivativeDifferentiatesToInput() throws {
        let x = FormulaNode.variable("x")
        let cases: [([FormulaNode], String)] = [
            ([.number("0")], "0"),
            ([.number("1")], "1"),
            ([.power([x], [.number("2")]), .operatorSymbol("+"), .number("4"), x, .operatorSymbol("-"), .number("2")], "-2 + 4*x + x**2"),
            ([.power([x], [.number("16")])], "x**16"),
            ([.power([.variable("e")], [x])], "exp(x)"),
            ([.power([.variable("e")], [.operatorSymbol("-"), x])], "exp(-x)"),
            ([.power([.variable("e")], [.number("2"), x, .operatorSymbol("+"), .number("1")])], "exp(1 + 2*x)"),
            ([.power([.variable("e")], [.operatorSymbol("-"), .number("1")])], "exp(-1)")
        ]
        for (nodes, expected) in cases {
            let snapshot = EditorSnapshot(expression: nodes, cursor: Cursor())
            let antiderivative = try PolynomialAntiderivative.integrate(snapshot)
            XCTAssertTrue(antiderivative.hasSuffix(" + C"))
            let expression = String(antiderivative.dropLast(4)).replacingOccurrences(of: "×", with: "*").replacingOccurrences(of: "e^", with: "E^")
            XCTAssertEqual(try SymEngineDifferentiator.differentiate(expression), expected)
        }
    }
    func testDegreeSixteenImplicitProductExpansionThroughRealKernel() throws {
        let factor = FormulaNode.paren([.variable("x"), .operatorSymbol("+"), .number("1")], close: .real)
        let snapshot = EditorSnapshot(expression: Array(repeating: factor, count: 16), cursor: Cursor())
        let result = try SymEngineExpander.expand(PolynomialExpansionRequest.compile(snapshot).expression)
        XCTAssertTrue(result.contains("12870*x**8"), result)
        XCTAssertTrue(result.contains("x**16"), result)
    }
    func testPolynomialExpansionRequestThroughRealKernel() throws {
        let snapshot = EditorSnapshot(expression: [.power([.variable("x"), .operatorSymbol("+"), .number("1")], [.number("2")])], cursor: Cursor())
        let request = try PolynomialExpansionRequest.compile(snapshot)
        XCTAssertEqual(try SymEngineExpander.expand(request.expression), "1 + 2*x + x**2")
    }
    func testTwoDigitPositiveQuadraticLogExplanationsMatchRealKernel() throws {
        for constant in [10, 23, 99] {
            let argument: [FormulaNode] = [.power([.variable("x")], [.number("2")]), .operatorSymbol("+"), .number(String(constant))]
            for node: FormulaNode in [.log(base: nil, argument: argument), .function("ln", argument, close: .real)] {
                let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [node])], cursor: Cursor())
                let result = try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression)
                XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result), result)
            }
        }
    }
    func testTwoDigitPowerExplanationsMatchRealKernel() throws {
        for coefficient in [-99, -12, 10, 99] {
            for power in [1, 2, 3, 16] {
                for constant in [10, 34, 99] {
                    let sign: [FormulaNode] = coefficient < 0 ? [.operatorSymbol("-")] : []
                    let body = sign + [.number(String(abs(coefficient))), .power([.variable("x")], [.number(String(power))]), .operatorSymbol("+"), .number(String(constant))]
                    let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
                    let result = try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression)
                    XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result), "\(body): \(result)")
                }
            }
        }
    }
    func testNegativePowerExplanationsMatchRealKernel() throws {
        for power in 1...16 {
            for constant: Int? in [nil, 0, 2, 9] {
                for operation in ["+", "-"] {
                    let suffix: [FormulaNode] = constant.map { [.operatorSymbol(operation), .number(String($0))] } ?? []
                    let body: [FormulaNode] = [.operatorSymbol("-"), .power([.variable("x")], [.number(String(power))])] + suffix
                    let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
                    let result = try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression)
                    XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result), "power \(power), result \(result)")
                }
            }
        }
    }
    func testScaledPowerExplanationsMatchRealKernel() throws {
        for coefficient in -9...9 {
            for power in 1...16 {
                for constant: Int? in [nil, 0, 1, 9] {
                    for operation in ["+", "-"] {
                        for explicit in [false, true] {
                            let sign: [FormulaNode] = coefficient < 0 ? [.operatorSymbol("-")] : []
                            let multiplication: [FormulaNode] = explicit ? [.operatorSymbol("*")] : []
                            let suffix: [FormulaNode] = constant.map { [.operatorSymbol(operation), .number(String($0))] } ?? []
                            let body = sign + [.number(String(abs(coefficient)))] + multiplication + [.power([.variable("x")], [.number(String(power))])] + suffix
                            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
                            let result = try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression)
                            XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result), "\(body): \(result)")
                        }
                    }
                }
            }
        }
    }
    func testPowerPlusConstantExplanationsMatchRealKernel() throws {
        for power in 1...16 {
            for constant in 0...9 {
                for operation in ["+", "-"] {
                    let body: [FormulaNode] = [.power([.variable("x")], [.number(String(power))]), .operatorSymbol(operation), .number(String(constant))]
                    let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
                    let result = try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression)
                    XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result), "\(body): \(result)")
                }
            }
        }
    }
    func testTwoDigitLinearExplanationsMatchRealKernel() throws {
        for coefficient in [-99, -23, -10, 10, 23, 99] {
            for constant in [0, 10, 34, 99] {
                for constantFirst in [false, true] {
                    let sign: [FormulaNode] = coefficient < 0 ? [.operatorSymbol("-")] : []
                    let body: [FormulaNode] = constantFirst
                        ? [.number(String(constant)), .operatorSymbol(coefficient < 0 ? "-" : "+"), .number(String(abs(coefficient))), .variable("x")]
                        : sign + [.number(String(abs(coefficient))), .variable("x"), .operatorSymbol("+"), .number(String(constant))]
                    let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
                    let result = try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression)
                    XCTAssertEqual(result, String(coefficient))
                    XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result))
                }
            }
        }
    }
    func testConstantFirstLinearExplanationsMatchRealKernel() throws {
        for constant in -3...3 {
            for coefficient in -9...9 {
                for explicit in [false, true] {
                    let sign: [FormulaNode] = constant < 0 ? [.operatorSymbol("-")] : []
                    let multiply: [FormulaNode] = explicit ? [.operatorSymbol("*")] : []
                    let body = sign + [.number(String(abs(constant))), .operatorSymbol(coefficient < 0 ? "-" : "+"), .number(String(abs(coefficient)))] + multiply + [.variable("x")]
                    let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
                    let result = try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression)
                    XCTAssertEqual(result, String(coefficient))
                    XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result))
                }
            }
        }
    }
    func testImplicitLinearExplanationsMatchRealKernel() throws {
        for negative in [false, true] {
            for constant: Int? in [nil, 0, 1, 9] {
                for operation in ["+", "-"] {
                    if !negative && constant == nil { continue }
                    let sign: [FormulaNode] = negative ? [.operatorSymbol("-")] : []
                    let suffix: [FormulaNode] = constant.map { [.operatorSymbol(operation), .number(String($0))] } ?? []
                    let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: sign + [.variable("x")] + suffix)], cursor: Cursor())
                    let result = try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression)
                    XCTAssertEqual(result, negative ? "-1" : "1")
                    XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result))
                }
            }
        }
    }
    func testScaledVariableExplanationsMatchRealKernel() throws {
        for coefficient in -9...9 {
            for explicit in [false, true] {
                let sign: [FormulaNode] = coefficient < 0 ? [.operatorSymbol("-")] : []
                let multiply: [FormulaNode] = explicit ? [.operatorSymbol("*")] : []
                let body = sign + [.number(String(abs(coefficient)))] + multiply + [.variable("x")]
                let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
                let result = try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression)
                XCTAssertEqual(result, String(coefficient))
                XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result))
            }
        }
    }
    func testLinearExplanationsMatchRealKernel() throws {
        for coefficient in -9...9 {
            for constant in 0...9 {
                for operation in ["+", "-"] {
                    for explicit in [false, true] {
                        let sign: [FormulaNode] = coefficient < 0 ? [.operatorSymbol("-")] : []
                        let multiply: [FormulaNode] = explicit ? [.operatorSymbol("*")] : []
                        let body: [FormulaNode] = sign + [.number(String(abs(coefficient)))] + multiply + [.variable("x"), .operatorSymbol(operation), .number(String(constant))]
                        let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
                        let result = try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression)
                        XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result), "\(body): \(result)")
                    }
                }
            }
        }
    }
    func testPositiveQuadraticRootExplanationsMatchRealKernel() throws {
        for constant in 1...99 {
            let radicand: [FormulaNode] = [.power([.variable("x")], [.number("2")]), .operatorSymbol("+"), .number(String(constant))]
            for radicand in [radicand, Array(radicand.reversed())] {
                for index: [FormulaNode]? in [nil, [.number("2")]] {
                    let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.radical(index: index, radicand: radicand)])], cursor: Cursor())
                    let result = try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression)
                    XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result), "constant \(constant): \(result)")
                }
            }
        }
    }
    func testPositiveQuadraticLogExplanationsMatchRealKernel() throws {
        for constant in 1...99 {
            let argument: [FormulaNode] = [.power([.variable("x")], [.number("2")]), .operatorSymbol("+"), .number(String(constant))]
            for argument in [argument, Array(argument.reversed())] {
                for node: FormulaNode in [.log(base: nil, argument: argument), .function("ln", argument, close: .real)] {
                    let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [node])], cursor: Cursor())
                    let result = try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression)
                    XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result), "constant \(constant): \(result)")
                }
            }
        }
    }
    func testExponentialExplanationsMatchRealKernel() throws {
        let bases: [FormulaNode] = [.variable("e")] + (2...10).map { .number(String($0)) }
        for base in bases {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.power([base], [.variable("x")])])], cursor: Cursor())
            let result = try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression)
            XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result), "\(base): \(result)")
        }
    }
    func testTrigonometricExplanationsMatchRealKernelInBothModes() throws {
        for name in ["sin", "cos"] {
            for degrees in [false, true] {
                let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function(name, [.variable("x")], close: .real)])], cursor: Cursor())
                let request = try SymbolicDerivativeRequest.compile(snapshot, degrees: degrees)
                let result = try SymEngineDifferentiator.differentiate(request.expression)
                XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result, degrees: degrees), "\(name) degrees=\(degrees) result=\(result)")
            }
        }
        for name in ["sin", "cos"] {
            for degrees in [false, true] {
                let square = FormulaNode.power([.variable("x")], [.number("2")])
                let squareSnapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function(name, [square], close: .real)])], cursor: Cursor())
                let squareRequest = try SymbolicDerivativeRequest.compile(squareSnapshot, degrees: degrees)
                let squareResult = try SymEngineDifferentiator.differentiate(squareRequest.expression)
                XCTAssertNotNil(DerivativeExplanation.steps(for: squareSnapshot, kernelResult: squareResult, degrees: degrees), "\(name) x² degrees=\(degrees): \(squareResult)")
                for power in 3...16 {
                    let inner = FormulaNode.power([.variable("x")], [.number(String(power))])
                    let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function(name, [inner], close: .real)])], cursor: Cursor())
                    let request = try SymbolicDerivativeRequest.compile(snapshot, degrees: degrees)
                    let result = try SymEngineDifferentiator.differentiate(request.expression)
                    XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result, degrees: degrees), "\(name) x^\(power) degrees=\(degrees): \(result)")
                }
                for argument: [FormulaNode] in [[.operatorSymbol("-"), .variable("x")], [.operatorSymbol("-"), .number("1"), .variable("x")], [.operatorSymbol("-"), .number("1"), .operatorSymbol("*"), .variable("x")]] {
                    let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function(name, argument, close: .real)])], cursor: Cursor())
                    let request = try SymbolicDerivativeRequest.compile(snapshot, degrees: degrees)
                    let result = try SymEngineDifferentiator.differentiate(request.expression)
                    XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result, degrees: degrees), "\(name), degrees=\(degrees): \(result)")
                }
                for coefficient in 2...9 {
                    for explicit in [false, true] {
                        for negative in [false, true] {
                            let argument: [FormulaNode] = (negative ? [.operatorSymbol("-")] : []) + [.number(String(coefficient))] + (explicit ? [.operatorSymbol("*")] : []) + [.variable("x")]
                            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function(name, argument, close: .real)])], cursor: Cursor())
                            let request = try SymbolicDerivativeRequest.compile(snapshot, degrees: degrees)
                            let result = try SymEngineDifferentiator.differentiate(request.expression)
                            XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result, degrees: degrees), "\(name) \(negative ? "-" : "")\(coefficient), degrees=\(degrees): \(result)")
                        }
                    }
                }
            }
        }
    }
    func testSignedConstantExplanationsMatchRealKernel() throws {
        for sign in ["+", "-"] {
            for node: FormulaNode in [.number("0"), .number("3"), .number("0.5"), .variable("e"), .variable("pi")] {
                let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.operatorSymbol(sign), node])], cursor: Cursor())
                let result = try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression)
                XCTAssertEqual(result, "0")
                XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result))
            }
        }
    }
    func testVariableAndConstantExplanationsMatchRealKernel() throws {
        for node: FormulaNode in [.number("5"), .number("0.5"), .variable("e"), .variable("pi"), .variable("π"), .variable("x")] {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [node])], cursor: Cursor())
            let result = try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression)
            XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result), "\(node): \(result)")
        }
    }
    func testEveryPowerExplanationMatchesRealKernel() throws {
        for power in 1...16 {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.power([.variable("x")], [.number(String(power))])])], cursor: Cursor())
            let request = try SymbolicDerivativeRequest.compile(snapshot)
            let result = try SymEngineDifferentiator.differentiate(request.expression)
            XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result), "power \(power), kernel \(result)")
        }
    }
    func testNegativeVariableDenominatorsThroughRealSymEngine() throws {
        let x = FormulaNode.variable("x")
        let positive: [FormulaNode] = [.power([x], [.number("2")]), .operatorSymbol("+"), .number("1")]
        let examples: [([FormulaNode], String)] = [
            ([.fraction([x], [.operatorSymbol("-"), .paren(positive, close: .real)])], "2*x**2/(1 + x**2)**2 - (1 + x**2)**(-1)"),
            ([x, .operatorSymbol("/"), .operatorSymbol("-"), .function("cosh", [x], close: .real)], "x*sinh(x)/cosh(x)**2 - cosh(x)**(-1)")
        ]
        for (body, expected) in examples {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
            XCTAssertEqual(try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression), expected)
        }
    }
    func testConstantBaseLogsThroughRealSymEngine() throws {
        let x = FormulaNode.variable("x")
        let argument: [FormulaNode] = [.power([x], [.number("2")]), .operatorSymbol("+"), .number("1")]
        for (base, expected) in [
            (FormulaNode.number("2"), "2*x/(log(2)*(1 + x**2))"),
            (FormulaNode.number("0.5"), "-2*x/(log(2)*(1 + x**2))"),
            (FormulaNode.variable("pi"), "2*x/(log(pi)*(1 + x**2))")
        ] {
            let body: [FormulaNode] = [.log(base: [base], argument: argument)]
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
            XCTAssertEqual(try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression), expected)
        }
    }
    func testPositiveBasePowersThroughRealSymEngine() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let positive: [FormulaNode] = [square, .operatorSymbol("+"), .number("1")]
        let power = FormulaNode.power(positive, [x])
        let examples: [([FormulaNode], String)] = [
            ([power], "(1 + x**2)**x*(2*x**2/(1 + x**2) + log(1 + x**2))"),
            ([.power([.variable("e")], [square])], "2*x*exp(x**2)"),
            ([.log(base: nil, argument: [power])], "2*x**2/(1 + x**2) + log(1 + x**2)"),
            ([.power([.number("2")], [x, .operatorSymbol("+"), .number("100")])], "2**(100 + x)*log(2)")
        ]
        for (body, expected) in examples {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
            XCTAssertEqual(try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression), expected)
        }
    }
    func testPositiveRootsThroughRealSymEngine() throws {
        let x = FormulaNode.variable("x")
        let positive: [FormulaNode] = [.power([x], [.number("2")]), .operatorSymbol("+"), .number("1")]
        let root = FormulaNode.radical(index: nil, radicand: positive)
        let examples: [([FormulaNode], String)] = [
            ([root], "x/sqrt(1 + x**2)"),
            ([.radical(index: [.number("3")], radicand: positive)], "(2/3)*x/(1 + x**2)**(2/3)"),
            ([.radical(index: nil, radicand: [.power([.variable("e")], [x])])], "(1/2)*exp(x)/sqrt(exp(x))"),
            ([.log(base: nil, argument: [root])], "x/(1 + x**2)")
        ]
        for (body, expected) in examples {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
            XCTAssertEqual(try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression), expected)
        }
    }
    func testPositiveVariableDenominatorsThroughRealSymEngine() throws {
        let x = FormulaNode.variable("x")
        let positive: [FormulaNode] = [.power([x], [.number("2")]), .operatorSymbol("+"), .number("1")]
        let examples: [([FormulaNode], String)] = [
            ([.fraction([x], positive)], "-2*x**2/(1 + x**2)**2 + (1 + x**2)**(-1)"),
            ([.fraction([.number("1")], positive)], "-2*x/(1 + x**2)**2"),
            ([.log(base: nil, argument: [.fraction([.number("1")], positive)])], "-2*x/(1 + x**2)"),
            ([.fraction([x], [.power([.variable("e")], [x])])], "-x*exp(-x) + exp(-x)")
        ]
        for (body, expected) in examples {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
            XCTAssertEqual(try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression), expected)
        }
    }
    func testPositiveLogarithmsThroughRealSymEngine() throws {
        let x = FormulaNode.variable("x")
        let positive: [FormulaNode] = [.power([x], [.number("2")]), .operatorSymbol("+"), .number("1")]
        let examples: [([FormulaNode], String)] = [
            ([.log(base: nil, argument: positive)], "2*x/(1 + x**2)"),
            ([.log(base: nil, argument: [.power([.variable("e")], [x])])], "1"),
            ([.log(base: nil, argument: [.function("cosh", [x], close: .real)])], "sinh(x)/cosh(x)"),
            ([.function("log", positive, close: .real)], "2*x/(log(10)*(1 + x**2))")
        ]
        for (body, expected) in examples {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
            XCTAssertEqual(try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression), expected)
        }
    }
    func testPiExpressionsThroughRealSymEngine() throws {
        let pi = FormulaNode.variable("pi"), x = FormulaNode.variable("x")
        let examples: [([FormulaNode], String)] = [
            ([pi, x], "pi"),
            ([.fraction([x], [pi])], "pi**(-1)"),
            ([.power([pi], [x])], "pi**x*log(pi)"),
            ([.function("sin", [pi, x], close: .real)], "pi*cos(x*pi)")
        ]
        for (body, expected) in examples {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
            let request = try SymbolicDerivativeRequest.compile(snapshot, degrees: false)
            XCTAssertEqual(try SymEngineDifferentiator.differentiate(request.expression), expected)
        }
        let degreeSine = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function("sin", [pi, x], close: .real)])], cursor: Cursor())
        let degreeRequest = try SymbolicDerivativeRequest.compile(degreeSine, degrees: true)
        XCTAssertEqual(try SymEngineDifferentiator.differentiate(degreeRequest.expression), "(1/180)*pi**2*cos((1/180)*x*pi**2)")
    }
    func testEntireFunctionsAndExponentialsThroughRealSymEngine() throws {
        let examples: [(String, String)] = [
            ("sinh", "cosh(x)"), ("cosh", "sinh(x)"), ("tanh", "1 - tanh(x)**2"),
            ("asinh", "(1 + x**2)**(-1/2)"), ("atan", "(1 + x**2)**(-1)")
        ]
        for (name, expected) in examples {
            let body: [FormulaNode] = [.function(name, [.variable("x")], close: .real)]
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
            let request = try SymbolicDerivativeRequest.compile(snapshot, degrees: false)
            XCTAssertEqual(try SymEngineDifferentiator.differentiate(request.expression), expected)
            if ["sinh", "cosh", "tanh"].contains(name) {
                for degrees in [false, true] {
                    let modeRequest = try SymbolicDerivativeRequest.compile(snapshot, degrees: degrees)
                    let result = try SymEngineDifferentiator.differentiate(modeRequest.expression)
                    XCTAssertEqual(result, expected)
                    XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result, degrees: degrees))
                }
            }
            if name == "asinh" || name == "atan" {
                for degrees in [false, true] {
                    let modeRequest = try SymbolicDerivativeRequest.compile(snapshot, degrees: degrees)
                    let result = try SymEngineDifferentiator.differentiate(modeRequest.expression)
                    let expectedMode = name == "atan" && degrees ? "180/(pi*(1 + x**2))" : expected
                    XCTAssertEqual(result, expectedMode)
                    XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result, degrees: degrees))
                }
            }
        }
        let atan = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function("atan", [.variable("x")], close: .real)])], cursor: Cursor())
        XCTAssertEqual(try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(atan, degrees: true).expression), "180/(pi*(1 + x**2))")
        for (base, exponent, expected) in [
            (FormulaNode.variable("e"), [FormulaNode.variable("x")], "exp(x)"),
            (FormulaNode.number("10"), [FormulaNode.operatorSymbol("-"), .variable("x")], "-10**(-x)*log(10)")
        ] {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.power([base], exponent)])], cursor: Cursor())
            XCTAssertEqual(try SymEngineDifferentiator.differentiate(SymbolicDerivativeRequest.compile(snapshot).expression), expected)
        }
    }
    func testTrigonometricAnglesThroughRealSymEngine() throws {
        for (name, radians, degrees) in [
            ("sin", "cos(x)", "(1/180)*pi*cos((1/180)*x*pi)"),
            ("cos", "-sin(x)", "(-1/180)*pi*sin((1/180)*x*pi)")
        ] {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function(name, [.variable("x")], close: .real)])], cursor: Cursor())
            let radRequest = try SymbolicDerivativeRequest.compile(snapshot, degrees: false)
            let degRequest = try SymbolicDerivativeRequest.compile(snapshot, degrees: true)
            XCTAssertEqual(try SymEngineDifferentiator.differentiate(radRequest.expression), radians)
            XCTAssertEqual(try SymEngineDifferentiator.differentiate(degRequest.expression), degrees)
        }
    }
    func testPolynomialSemanticsThroughRealSymEngine() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let examples: [([FormulaNode], String)] = [
            ([x, .operatorSymbol("/"), .number("2"), .operatorSymbol("+"), .number("0.5"), square], "1/2 + x"),
            ([.operatorSymbol("-"), square], "-2*x"),
            ([.number("2"), .paren([x, .operatorSymbol("+"), .number("1")], close: .real)], "2"),
            ([x, .operatorSymbol("+"), x, .operatorSymbol("*"), x], "1 + 2*x")
        ]
        for (body, expected) in examples {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
            let request = try SymbolicDerivativeRequest.compile(snapshot)
            XCTAssertEqual(try SymEngineDifferentiator.differentiate(request.expression, variable: request.variable), expected)
        }
    }
    func testEditorPolynomialThroughRealSymEngine() throws {
        var editor = MathEditor()
        ["derivative", "x", "sq", "+", "2", "x"].forEach { editor.input($0) }
        let request = try SymbolicDerivativeRequest.compile(editor.snapshot)
        XCTAssertEqual(request.expression, "((x^2)+(2*x))")
        XCTAssertEqual(try SymEngineDifferentiator.differentiate(request.expression, variable: request.variable), "2 + 2*x")
    }
}
