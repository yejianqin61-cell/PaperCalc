import XCTest
@testable import MathEditorCore

final class DerivativeExplanationTests: XCTestCase {
    func testInverseFunctionExplanationsRespectDomainsAndAngleMode() throws {
        let asinh = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function("asinh", [.variable("x")], close: .real)])], cursor: Cursor())
        for degrees in [false, true] {
            let steps = try XCTUnwrap(DerivativeExplanation.steps(for: asinh, kernelResult: "(1 + x**2)**(-1/2)", degrees: degrees))
            XCTAssertTrue(steps.last?.contains("所有实数") == true)
            XCTAssertNil(DerivativeExplanation.steps(for: asinh, kernelResult: "0", degrees: degrees))
        }
        let atan = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function("atan", [.variable("x")], close: .real)])], cursor: Cursor())
        XCTAssertNotNil(DerivativeExplanation.steps(for: atan, kernelResult: "(1 + x**2)**(-1)", degrees: false))
        XCTAssertNotNil(DerivativeExplanation.steps(for: atan, kernelResult: "180/(pi*(1 + x**2))", degrees: true))
        XCTAssertNil(DerivativeExplanation.steps(for: atan, kernelResult: "(1 + x**2)**(-1)", degrees: true))
        XCTAssertNil(DerivativeExplanation.steps(for: atan, kernelResult: "180/(pi*(1 + x**2))", degrees: false))
    }
    func testHyperbolicExplanationsDoNotDependOnAngleMode() {
        for (name, result) in [("sinh", "cosh(x)"), ("cosh", "sinh(x)"), ("tanh", "1 - tanh(x)**2")] {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function(name, [.variable("x")], close: .real)])], cursor: Cursor())
            for degrees in [false, true] {
                XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result, degrees: degrees))
                XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "0", degrees: degrees))
            }
            let composed = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function(name, [.number("2"), .variable("x")], close: .real)])], cursor: Cursor())
            XCTAssertNil(DerivativeExplanation.steps(for: composed, kernelResult: result))
        }
    }
    func testTwoDigitTrigonometricPowers() {
        for (power, radians, degrees) in [(10, "10*x**9*cos(x**10)", "(1/18)*x**9*pi*cos((1/180)*x**10*pi)"),
                                           (16, "16*x**15*cos(x**16)", "(4/45)*x**15*pi*cos((1/180)*x**16*pi)")] {
            let node = FormulaNode.power([.variable("x")], [.number(String(power))])
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function("sin", [node], close: .real)])], cursor: Cursor())
            XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: radians, degrees: false))
            XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: degrees, degrees: true))
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: radians, degrees: true))
        }
    }
    func testHigherPowerTrigonometricExplanationRequiresMatchingResult() {
        for (name, radians, degrees) in [("sin", "3*x**2*cos(x**3)", "(1/60)*x**2*pi*cos((1/180)*x**3*pi)"),
                                          ("cos", "-3*x**2*sin(x**3)", "(-1/60)*x**2*pi*sin((1/180)*x**3*pi)")] {
            let cube = FormulaNode.power([.variable("x")], [.number("3")])
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function(name, [cube], close: .real)])], cursor: Cursor())
            XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: radians, degrees: false))
            XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: degrees, degrees: true))
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: radians, degrees: true))
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "0", degrees: false))
        }
    }
    func testSquareTrigonometricChainRuleRequiresMatchingModeAndResult() {
        let square = FormulaNode.power([.variable("x")], [.number("2")])
        for (name, degrees, result) in [("sin", false, "2*x*cos(x**2)"), ("cos", false, "-2*x*sin(x**2)"),
                                        ("sin", true, "(1/90)*x*pi*cos((1/180)*x**2*pi)"),
                                        ("cos", true, "(-1/90)*x*pi*sin((1/180)*x**2*pi)")] {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function(name, [square], close: .real)])], cursor: Cursor())
            XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result, degrees: degrees))
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result, degrees: !degrees))
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "0", degrees: degrees))
        }
    }
    func testNegativeUnitTrigonometricArgumentExplanation() throws {
        for (name, radians, degrees) in [("sin", "-cos(x)", "(-1/180)*pi*cos((1/180)*x*pi)"),
                                          ("cos", "-sin(x)", "(-1/180)*pi*sin((1/180)*x*pi)")] {
            for argument: [FormulaNode] in [[.operatorSymbol("-"), .variable("x")], [.operatorSymbol("-"), .number("1"), .variable("x")], [.operatorSymbol("-"), .number("1"), .operatorSymbol("*"), .variable("x")]] {
                let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function(name, argument, close: .real)])], cursor: Cursor())
                XCTAssertEqual(try XCTUnwrap(DerivativeExplanation.steps(for: snapshot, kernelResult: radians, degrees: false)).count, 4)
                XCTAssertEqual(try XCTUnwrap(DerivativeExplanation.steps(for: snapshot, kernelResult: degrees, degrees: true)).count, 4)
                XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: radians, degrees: true))
                XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "0", degrees: false))
            }
        }
    }
    func testNegativeLinearTrigonometricExplanationIncludesParity() throws {
        for (name, degrees, result) in [("sin", false, "-2*cos(2*x)"), ("cos", false, "-2*sin(2*x)"),
                                        ("sin", true, "(-1/90)*pi*cos((1/90)*x*pi)"),
                                        ("cos", true, "(-1/90)*pi*sin((1/90)*x*pi)")] {
            let argument: [FormulaNode] = [.operatorSymbol("-"), .number("2"), .variable("x")]
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function(name, argument, close: .real)])], cursor: Cursor())
            let steps = try XCTUnwrap(DerivativeExplanation.steps(for: snapshot, kernelResult: result, degrees: degrees))
            XCTAssertTrue(steps.contains { $0.contains(name == "sin" ? "偶函数" : "奇函数") })
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "0", degrees: degrees))
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result, degrees: !degrees))
        }
    }
    func testLinearTrigonometricChainRuleRequiresMatchingModeAndResult() {
        for (name, degrees, result) in [("sin", false, "2*cos(2*x)"), ("cos", false, "-2*sin(2*x)"),
                                        ("sin", true, "(1/90)*pi*cos((1/90)*x*pi)"),
                                        ("cos", true, "(-1/90)*pi*sin((1/90)*x*pi)")] {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function(name, [.number("2"), .variable("x")], close: .real)])], cursor: Cursor())
            XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result, degrees: degrees))
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result, degrees: !degrees))
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "0", degrees: degrees))
        }
    }
    func testAdditionalPositiveIntegerExponentialExplanations() {
        for base in 2...9 {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.power([.number(String(base))], [.variable("x")])])], cursor: Cursor())
            XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "\(base)**x*log(\(base))"))
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "0"))
        }
        for base in ["0", "1", "11", "2.5"] {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.power([.number(base)], [.variable("x")])])], cursor: Cursor())
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "\(base)**x*log(\(base))"))
        }
    }
    func testScaledPowerExplanationAndBounds() throws {
        let x = FormulaNode.variable("x"), square = FormulaNode.power([.variable("x")], [.number("2")])
        let body: [FormulaNode] = [.operatorSymbol("-"), .number("2"), square, .operatorSymbol("+"), .number("3")]
        let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
        XCTAssertEqual(try XCTUnwrap(DerivativeExplanation.steps(for: snapshot, kernelResult: "-4*x")).count, 4)
        XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "4*x"))
        for invalid: [FormulaNode] in [[.number("2"), square, .operatorSymbol("+"), x], [.number("100"), square], [.number("2"), .power([x], [.number("17")])]] {
            let input = EditorSnapshot(expression: [.derivative(variable: "x", body: invalid)], cursor: Cursor())
            XCTAssertNil(DerivativeExplanation.steps(for: input, kernelResult: "-4*x"))
        }
    }
    func testPowerPlusConstantExplanationRequiresMatchingResult() throws {
        let x = FormulaNode.variable("x")
        let body: [FormulaNode] = [.power([x], [.number("3")]), .operatorSymbol("-"), .number("2")]
        let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
        let steps = try XCTUnwrap(DerivativeExplanation.steps(for: snapshot, kernelResult: "3*x**2"))
        XCTAssertEqual(steps.count, 3)
        XCTAssertTrue(steps[2].contains("常数 2"))
        XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "3*x"))
        for invalid: [FormulaNode] in [[.power([x], [.number("0")]), .operatorSymbol("+"), .number("1")], [.power([x], [.number("17")]), .operatorSymbol("+"), .number("1")], [.power([x], [.number("3")]), .operatorSymbol("+"), x]] {
            let input = EditorSnapshot(expression: [.derivative(variable: "x", body: invalid)], cursor: Cursor())
            XCTAssertNil(DerivativeExplanation.steps(for: input, kernelResult: "3*x**2"))
        }
    }
    func testTwoDigitPowerExplanation() throws {
        let square = FormulaNode.power([.variable("x")], [.number("2")])
        for (body, result) in [
            ([FormulaNode.number("12"), square, .operatorSymbol("+"), .number("34")], "24*x"),
            ([FormulaNode.operatorSymbol("-"), .number("99"), square], "-198*x"),
            ([square, .operatorSymbol("-"), .number("99")], "2*x")
        ] {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
            XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result))
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "wrong"))
        }
    }
    func testNegativePowerExplanation() throws {
        let power = FormulaNode.power([.variable("x")], [.number("3")])
        for suffix: [FormulaNode] in [[], [.operatorSymbol("+"), .number("2")], [.operatorSymbol("-"), .number("2")]] {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.operatorSymbol("-"), power] + suffix)], cursor: Cursor())
            XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "-3*x**2"))
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "3*x**2"))
        }
    }
    func testTwoDigitLinearExplanations() throws {
        let examples: [([FormulaNode], String)] = [
            ([.number("12"), .variable("x"), .operatorSymbol("+"), .number("34")], "12"),
            ([.number("99"), .operatorSymbol("-"), .number("23"), .variable("x")], "-23"),
            ([.operatorSymbol("-"), .number("99"), .variable("x")], "-99")
        ]
        for (body, result) in examples {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
            XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: result))
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "wrong"))
        }
    }
    func testConstantFirstLinearExplanation() throws {
        let examples: [([FormulaNode], String)] = [
            ([.number("3"), .operatorSymbol("-"), .number("2"), .variable("x")], "-2"),
            ([.operatorSymbol("-"), .number("4"), .operatorSymbol("+"), .variable("x")], "1"),
            ([.number("1"), .operatorSymbol("+"), .number("0"), .operatorSymbol("*"), .variable("x")], "0")
        ]
        for (body, expected) in examples {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
            XCTAssertEqual(try XCTUnwrap(DerivativeExplanation.steps(for: snapshot, kernelResult: expected)).count, 3)
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "wrong"))
        }
    }
    func testImplicitLinearCoefficients() throws {
        let x = FormulaNode.variable("x")
        for (body, expected) in [
            ([FormulaNode.operatorSymbol("-"), x], "-1"),
            ([x, .operatorSymbol("+"), .number("3")], "1"),
            ([FormulaNode.operatorSymbol("-"), x, .operatorSymbol("-"), .number("2")], "-1")
        ] {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
            XCTAssertNotNil(DerivativeExplanation.steps(for: snapshot, kernelResult: expected))
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "0"))
        }
    }
    func testScaledVariableExplanationRequiresMatchingResult() throws {
        for (body, result) in [
            ([FormulaNode.number("2"), .variable("x")], "2"),
            ([FormulaNode.operatorSymbol("-"), .number("3"), .operatorSymbol("*"), .variable("x")], "-3"),
            ([FormulaNode.number("0"), .variable("x")], "0")
        ] {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
            XCTAssertEqual(try XCTUnwrap(DerivativeExplanation.steps(for: snapshot, kernelResult: result)).count, 2)
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "wrong"))
        }
    }
    func testLinearCombinationStepsAndRejection() throws {
        let body: [FormulaNode] = [.operatorSymbol("-"), .number("2"), .variable("x"), .operatorSymbol("+"), .number("3")]
        let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor())
        let steps = try XCTUnwrap(DerivativeExplanation.steps(for: snapshot, kernelResult: "-2"))
        XCTAssertEqual(steps.count, 3)
        XCTAssertTrue(steps[1].contains("−") || steps[1].contains("-2"))
        XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "2"))
        for rejected: [FormulaNode] in [[.number("2"), .variable("x"), .operatorSymbol("+"), .variable("x")], [.number("2"), .variable("x"), .operatorSymbol("/"), .number("3")], [.number("100"), .variable("x"), .operatorSymbol("+"), .number("3")]] {
            let input = EditorSnapshot(expression: [.derivative(variable: "x", body: rejected)], cursor: Cursor())
            XCTAssertNil(DerivativeExplanation.steps(for: input, kernelResult: "2"))
        }
    }
    func testConstantFirstQuadraticExplanationsAndBounds() throws {
        let square = FormulaNode.power([.variable("x")], [.number("2")])
        for constant in [1, 10, 99] {
            let argument: [FormulaNode] = [.number(String(constant)), .operatorSymbol("+"), square]
            for (node, result): (FormulaNode, String) in [
                (.log(base: nil, argument: argument), "2*x/(\(constant) + x**2)"),
                (.radical(index: nil, radicand: argument), "x/sqrt(\(constant) + x**2)")
            ] {
                let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [node])], cursor: Cursor())
                let steps = try XCTUnwrap(DerivativeExplanation.steps(for: snapshot, kernelResult: result))
                XCTAssertTrue(steps[0].contains("加法交换律"))
                XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "1"))
            }
        }
        for expression: [FormulaNode] in [[.number("0"), .operatorSymbol("+"), square], [.number("100"), .operatorSymbol("+"), square], [.number("1"), .operatorSymbol("-"), square]] {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.log(base: nil, argument: expression)])], cursor: Cursor())
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "2*x/(1 + x**2)"))
        }
    }
    func testPositiveQuadraticRootExplanationAndBounds() throws {
        let square = FormulaNode.power([.variable("x")], [.number("2")])
        for constant in 1...99 {
            let radicand: [FormulaNode] = [square, .operatorSymbol("+"), .number(String(constant))]
            for index: [FormulaNode]? in [nil, [.number("2")]] {
                let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.radical(index: index, radicand: radicand)])], cursor: Cursor())
                let steps = try XCTUnwrap(DerivativeExplanation.steps(for: snapshot, kernelResult: "x/sqrt(\(constant) + x**2)"))
                XCTAssertEqual(steps.count, 4)
                XCTAssertTrue(steps[0].contains("> 0"))
                XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "1"))
            }
        }
        for radicand: [FormulaNode] in [[square], [square, .operatorSymbol("+"), .number("0")], [square, .operatorSymbol("-"), .number("1")], [square, .operatorSymbol("+"), .number("100")]] {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.radical(index: nil, radicand: radicand)])], cursor: Cursor())
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "x/sqrt(1 + x**2)"))
        }
        let outside = EditorSnapshot(expression: [.derivative(variable: "x", body: [.radical(index: nil, radicand: [square, .operatorSymbol("+"), .number("100")])])], cursor: Cursor())
        XCTAssertNil(DerivativeExplanation.steps(for: outside, kernelResult: "x/sqrt(100 + x**2)"))
        let cube = EditorSnapshot(expression: [.derivative(variable: "x", body: [.radical(index: [.number("3")], radicand: [square, .operatorSymbol("+"), .number("1")])])], cursor: Cursor())
        XCTAssertNil(DerivativeExplanation.steps(for: cube, kernelResult: "x/sqrt(1 + x**2)"))
    }
    func testPositiveQuadraticLogExplanationRequiresDomainAndMatchingResult() throws {
        let x = FormulaNode.variable("x"), square = FormulaNode.power([.variable("x")], [.number("2")])
        for constant in 1...9 {
            let argument: [FormulaNode] = [square, .operatorSymbol("+"), .number(String(constant))]
            for node: FormulaNode in [.log(base: nil, argument: argument), .function("ln", argument, close: .real)] {
                let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [node])], cursor: Cursor())
                let steps = try XCTUnwrap(DerivativeExplanation.steps(for: snapshot, kernelResult: "2*x/(\(constant) + x**2)"))
                XCTAssertEqual(steps.count, 4)
                XCTAssertTrue(steps[0].contains("> 0"))
                XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "1"))
            }
        }
        for argument: [FormulaNode] in [[x], [square], [square, .operatorSymbol("+"), .number("0")], [square, .operatorSymbol("-"), .number("1")]] {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.log(base: nil, argument: argument)])], cursor: Cursor())
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "2*x/(1 + x**2)"))
        }
    }
    func testExponentialExplanationRequiresMatchingKernelResult() {
        for (base, expected) in [(FormulaNode.variable("e"), "exp(x)"), (FormulaNode.number("10"), "10**x*log(10)")] {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.power([base], [.variable("x")])])], cursor: Cursor())
            XCTAssertEqual(DerivativeExplanation.steps(for: snapshot, kernelResult: expected)?.count, 2)
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "1"))
        }
        let composed = EditorSnapshot(expression: [.derivative(variable: "x", body: [.power([.variable("e")], [.power([.variable("x")], [.number("2")])])])], cursor: Cursor())
        XCTAssertNil(DerivativeExplanation.steps(for: composed, kernelResult: "2*x*exp(x**2)"))
    }
    func testTrigonometricExplanationRespectsAngleUnit() throws {
        for (name, radians, degrees) in [
            ("sin", "cos(x)", "(1/180)*pi*cos((1/180)*x*pi)"),
            ("cos", "-sin(x)", "(-1/180)*pi*sin((1/180)*x*pi)")
        ] {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function(name, [.variable("x")], close: .real)])], cursor: Cursor())
            XCTAssertEqual(DerivativeExplanation.steps(for: snapshot, kernelResult: radians, degrees: false)?.count, 2)
            XCTAssertEqual(DerivativeExplanation.steps(for: snapshot, kernelResult: degrees, degrees: true)?.count, 3)
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: radians, degrees: true))
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: degrees, degrees: false))
        }
        let composed = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function("sin", [.number("2"), .variable("x")], close: .real)])], cursor: Cursor())
        XCTAssertNotNil(DerivativeExplanation.steps(for: composed, kernelResult: "2*cos(2*x)", degrees: false))
        let nonlinear = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function("sin", [.power([.variable("x")], [.number("17")])], close: .real)])], cursor: Cursor())
        XCTAssertNil(DerivativeExplanation.steps(for: nonlinear, kernelResult: "17*x**16*cos(x**17)", degrees: false))
    }
    func testPositiveQuadraticLogSupportsTwoDigitConstants() throws {
        for constant in [10, 23, 99] {
            let argument: [FormulaNode] = [.power([.variable("x")], [.number("2")]), .operatorSymbol("+"), .number(String(constant))]
            for node: FormulaNode in [.log(base: nil, argument: argument), .function("ln", argument, close: .real)] {
                let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [node])], cursor: Cursor())
                let steps = try XCTUnwrap(DerivativeExplanation.steps(for: snapshot, kernelResult: "2*x/(\(constant) + x**2)"))
                XCTAssertTrue(steps[0].contains("> 0"))
                XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "1"))
            }
        }
        let argument: [FormulaNode] = [.power([.variable("x")], [.number("2")]), .operatorSymbol("+"), .number("100")]
        let outOfScope = EditorSnapshot(expression: [.derivative(variable: "x", body: [.log(base: nil, argument: argument)])], cursor: Cursor())
        XCTAssertNil(DerivativeExplanation.steps(for: outOfScope, kernelResult: "2*x/(100 + x**2)"))
    }
    func testSignedConstantExplanationRequiresMatchingResult() throws {
        for sign in ["+", "-"] {
            for node: FormulaNode in [.number("3"), .number("0.5"), .variable("e"), .variable("pi")] {
                let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.operatorSymbol(sign), node])], cursor: Cursor())
                XCTAssertEqual(try XCTUnwrap(DerivativeExplanation.steps(for: snapshot, kernelResult: "0")).count, 2)
                XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "1"))
            }
        }
    }
    func testVariableAndConstantsRequireMatchingKernelResults() throws {
        for node: FormulaNode in [.number("5"), .number("0.5"), .variable("e"), .variable("pi"), .variable("π")] {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [node])], cursor: Cursor())
            XCTAssertEqual(DerivativeExplanation.steps(for: snapshot, kernelResult: "0")?.count, 2)
            XCTAssertNil(DerivativeExplanation.steps(for: snapshot, kernelResult: "1"))
        }
        let x = EditorSnapshot(expression: [.derivative(variable: "x", body: [.variable("x")])], cursor: Cursor())
        XCTAssertEqual(DerivativeExplanation.steps(for: x, kernelResult: "1")?.count, 2)
        XCTAssertNil(DerivativeExplanation.steps(for: x, kernelResult: "0"))
        let invalid = EditorSnapshot(expression: [.derivative(variable: "x", body: [.number("1..2")])], cursor: Cursor())
        XCTAssertNil(DerivativeExplanation.steps(for: invalid, kernelResult: "0"))
    }
    private func power(_ n: String) -> EditorSnapshot {
        EditorSnapshot(expression: [.derivative(variable: "x", body: [.power([.variable("x")], [.number(n)])])], cursor: Cursor())
    }

    func testPowerStepsRequireMatchingKernelResult() throws {
        let steps = try XCTUnwrap(DerivativeExplanation.steps(for: power("3"), kernelResult: "3*x**2"))
        XCTAssertEqual(steps.count, 3)
        XCTAssertTrue(steps[0].contains("幂函数求导公式"))
        XCTAssertTrue(steps[1].contains("n = 3"))
        XCTAssertTrue(steps[2].contains("3x^(2)"))
        XCTAssertNil(DerivativeExplanation.steps(for: power("3"), kernelResult: "3*x"))
        XCTAssertNil(DerivativeExplanation.steps(for: power("0"), kernelResult: "0"))
        XCTAssertNil(DerivativeExplanation.steps(for: power("17"), kernelResult: "17*x**16"))
        let other = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function("sin", [.variable("x")], close: .real)])], cursor: Cursor())
        XCTAssertNil(DerivativeExplanation.steps(for: other, kernelResult: "cos(x)"))
    }
}
