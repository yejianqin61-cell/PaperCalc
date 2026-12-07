import XCTest
@testable import MathEditorCore

final class SymbolicDerivativeRequestTests: XCTestCase {
    func testCancelledNonzeroConstantDivisors() throws {
        let x = FormulaNode.variable("x")
        let positive: [FormulaNode] = [x, .operatorSymbol("-"), x, .operatorSymbol("+"), .number("2")]
        let negative: [FormulaNode] = [x, .operatorSymbol("-"), x, .operatorSymbol("-"), .number("2")]
        for divisor in [positive, negative] {
            XCTAssertNoThrow(try request([.fraction([x], divisor)]))
            XCTAssertNoThrow(try request([x, .operatorSymbol("/"), .paren(divisor, close: .real)]))
        }
        let zero: [FormulaNode] = [x, .operatorSymbol("-"), x]
        XCTAssertThrowsError(try request([.fraction([x], zero)]))
        XCTAssertThrowsError(try request([x, .operatorSymbol("/"), .paren(zero, close: .real)]))
        let invalid: [FormulaNode] = [x, .operatorSymbol("-"), x, .operatorSymbol("+"), .fraction([.number("1")], [x])]
        XCTAssertThrowsError(try request([.fraction([x], invalid)]))
    }
    func testPiIsExactConstantInProductsFractionsAndPowers() throws {
        for pi in [FormulaNode.variable("pi"), .variable("π")] {
            XCTAssertEqual(try request([pi, .variable("x")]).expression, "(pi*x)")
            XCTAssertEqual(try request([.fraction([.variable("x")], [pi])]).expression, "(x/pi)")
            XCTAssertEqual(try request([.power([pi], [.variable("x")])]).expression, "(pi^x)")
            let sine = FormulaNode.function("sin", [pi, .variable("x")], close: .real)
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [sine])], cursor: Cursor())
            XCTAssertEqual(try SymbolicDerivativeRequest.compile(snapshot, degrees: false).expression, "sin((pi*x))")
            XCTAssertEqual(try SymbolicDerivativeRequest.compile(snapshot, degrees: true).expression, "sin((((pi*x)*pi)/180))")
        }
        XCTAssertThrowsError(try request([.variable("y")]))
    }
    private func request(_ body: [FormulaNode]) throws -> SymbolicDerivativeRequest {
        try SymbolicDerivativeRequest.compile(EditorSnapshot(expression: [.derivative(variable: "x", body: body)], cursor: Cursor()))
    }

    func testPolynomialAndExactDecimalCompilation() throws {
        let body: [FormulaNode] = [.number("2"), .variable("x"), .operatorSymbol("+"), .power([.variable("x")], [.number("2")]), .operatorSymbol("-"), .number("0.5")]
        let result = try request(body)
        XCTAssertEqual(result.variable, "x")
        XCTAssertEqual(result.expression, "(((2*x)+(x^2))-(5/10))")
        XCTAssertEqual(try request([.variable("x"), .operatorSymbol("/"), .number("2")]).expression, "(x/2)")
        XCTAssertEqual(try request([.fraction([.variable("x")], [.number("2")])]).expression, "(x/2)")
        XCTAssertEqual(try request([.operatorSymbol("-"), .variable("x"), .operatorSymbol("*"), .number("3")]).expression, "((-x)*3)")
    }

    func testSineCosineRespectAngleModeAndNesting() throws {
        let sine = FormulaNode.function("sin", [.variable("x")], close: .real)
        let cosine = FormulaNode.function("cos", [sine], close: .real)
        let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.number("2"), cosine])], cursor: Cursor())
        XCTAssertEqual(try SymbolicDerivativeRequest.compile(snapshot, degrees: false).expression, "(2*cos(sin(x)))")
        XCTAssertEqual(try SymbolicDerivativeRequest.compile(snapshot, degrees: true).expression, "(2*cos(((sin(((x*pi)/180))*pi)/180)))")
        let empty = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function("sin", [], close: .ghost)])], cursor: Cursor())
        XCTAssertThrowsError(try SymbolicDerivativeRequest.compile(empty))
    }

    func testEntireFunctionsAndRestrictedExponentials() throws {
        for name in ["sinh", "cosh", "tanh", "asinh"] {
            let snapshot = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function(name, [.variable("x")], close: .real)])], cursor: Cursor())
            XCTAssertEqual(try SymbolicDerivativeRequest.compile(snapshot, degrees: true).expression, "\(name)(x)")
            XCTAssertEqual(try SymbolicDerivativeRequest.compile(snapshot, degrees: false).expression, "\(name)(x)")
        }
        let atan = EditorSnapshot(expression: [.derivative(variable: "x", body: [.function("atan", [.variable("x")], close: .real)])], cursor: Cursor())
        XCTAssertEqual(try SymbolicDerivativeRequest.compile(atan, degrees: false).expression, "atan(x)")
        XCTAssertEqual(try SymbolicDerivativeRequest.compile(atan, degrees: true).expression, "((atan(x)*180)/pi)")
        XCTAssertEqual(try request([.power([.variable("e")], [.variable("x")])]).expression, "(E^x)")
        XCTAssertEqual(try request([.power([.number("10")], [.operatorSymbol("-"), .variable("x")])]).expression, "(10^(-x))")
        for body: [FormulaNode] in [
            [.power([.number("0")], [.variable("x")])],
            [.power([.operatorSymbol("-"), .number("2")], [.variable("x")])],
            [.power([.variable("x")], [.variable("x")])],
            [.function("acosh", [.variable("x")], close: .real)],
            [.function("atanh", [.variable("x")], close: .real)]
        ] { XCTAssertThrowsError(try request(body), "\(body)") }
    }

    func testGeneralPowersRequireStrictlyPositiveBase() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let positive: [FormulaNode] = [square, .operatorSymbol("+"), .number("1")]
        XCTAssertEqual(try request([.power(positive, [x])]).expression, "(((x^2)+1)^x)")
        XCTAssertEqual(try request([.power([.variable("e")], [square])]).expression, "(E^(x^2))")
        XCTAssertEqual(try request([.power([.number("2")], [x, .operatorSymbol("+"), .number("100")])]).expression, "(2^(x+100))")
        XCTAssertEqual(try request([.log(base: nil, argument: [.power(positive, [x])])]).expression, "log((((x^2)+1)^x))")
        for base: [FormulaNode] in [[x], [square], [.number("0")], [square, .operatorSymbol("-") , .number("1")]] {
            XCTAssertThrowsError(try request([.power(base, [x])]), "\(base)")
        }
        XCTAssertThrowsError(try request([.power(positive, [])]))
        XCTAssertThrowsError(try request([.power(positive, [.fraction([x], [x])])]))
    }

    func testLogarithmsRequireProvablyPositiveArguments() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let positive: [FormulaNode] = [square, .operatorSymbol("+"), .number("1")]
        XCTAssertEqual(try request([.log(base: nil, argument: positive)]).expression, "log(((x^2)+1))")
        XCTAssertEqual(try request([.function("log", positive, close: .real)]).expression, "(log(((x^2)+1))/log(10))")
        XCTAssertEqual(try request([.log(base: nil, argument: [.power([.variable("e")], [x])])]).expression, "log((E^x))")
        XCTAssertEqual(try request([.log(base: nil, argument: [.function("cosh", [x], close: .real)])]).expression, "log(cosh(x))")
        let rejected: [[FormulaNode]] = [
            [x], [square], [square, .operatorSymbol("+"), .number("0")],
            [square, .operatorSymbol("-"), .number("1")],
            [.operatorSymbol("-"), .number("1")],
            [.function("sinh", [x], close: .real)],
            [.paren(positive, close: .real), .operatorSymbol("*"), .number("0")],
            [.paren(positive, close: .real), .operatorSymbol("*"), .operatorSymbol("-"), .number("1")]
        ]
        for argument in rejected { XCTAssertThrowsError(try request([.log(base: nil, argument: argument)]), "\(argument)") }
        XCTAssertNoThrow(try request([.log(base: nil, argument: [.paren(positive, close: .real), .operatorSymbol("*"), .number("2")])]))
    }

    func testConstantBaseLogarithmsRequireValidBaseAndArgument() throws {
        let x = FormulaNode.variable("x")
        let positive: [FormulaNode] = [.power([x], [.number("2")]), .operatorSymbol("+"), .number("1")]
        XCTAssertEqual(try request([.log(base: [.number("2")], argument: positive)]).expression, "(log(((x^2)+1))/log(2))")
        XCTAssertEqual(try request([.log(base: [.number("0.5")], argument: positive)]).expression, "(log(((x^2)+1))/log((5/10)))")
        for base: [FormulaNode] in [[.number("0")], [.number("1")], [.number("01.00")], [.operatorSymbol("-"), .number("2")], [x]] {
            XCTAssertThrowsError(try request([.log(base: base, argument: positive)]), "\(base)")
        }
        for base: FormulaNode in [.variable("e"), .variable("pi"), .variable("π")] {
            XCTAssertNoThrow(try request([.log(base: [base], argument: positive)]))
        }
        XCTAssertThrowsError(try request([.log(base: [.number("2")], argument: [x])]))
        XCTAssertThrowsError(try request([.log(base: [], argument: positive)]))
    }

    func testDivisionRequiresProvablyNonzeroDenominator() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let positive: [FormulaNode] = [square, .operatorSymbol("+"), .number("1")]
        let fraction = FormulaNode.fraction([x], positive)
        XCTAssertEqual(try request([fraction]).expression, "(x/((x^2)+1))")
        XCTAssertEqual(try request([x, .operatorSymbol("/"), .paren(positive, close: .real)]).expression, "(x/(((x^2)+1)))")
        let exponential = FormulaNode.power([.variable("e")], [x])
        XCTAssertEqual(try request([.fraction([x], [exponential])]).expression, "(x/(E^x))")
        let positiveFraction = FormulaNode.fraction([.number("1")], positive)
        XCTAssertEqual(try request([.log(base: nil, argument: [positiveFraction])]).expression, "log((1/((x^2)+1)))")
        for denominator: [FormulaNode] in [[x], [square], [square, .operatorSymbol("-"), .number("1")], [.function("sin", [x], close: .real)]] {
            XCTAssertThrowsError(try request([.fraction([x], denominator)]), "\(denominator)")
        }
        XCTAssertNoThrow(try request([.fraction([x], [.operatorSymbol("-"), .number("2")])]))
    }

    func testNegativeVariableDenominatorsMustBeStrictlyNegative() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let positive: [FormulaNode] = [square, .operatorSymbol("+"), .number("1")]
        let negative: [FormulaNode] = [.operatorSymbol("-"), .paren(positive, close: .real)]
        XCTAssertEqual(try request([.fraction([x], negative)]).expression, "(x/(-(((x^2)+1))))")
        XCTAssertEqual(try request([x, .operatorSymbol("/"), .operatorSymbol("-"), .function("cosh", [x], close: .real)]).expression, "(x/(-cosh(x)))")
        XCTAssertThrowsError(try request([.fraction([x], [.operatorSymbol("-"), square])]))
        XCTAssertThrowsError(try request([.fraction([x], [.operatorSymbol("-"), x])]))
        XCTAssertThrowsError(try request([.log(base: nil, argument: negative)]))
        XCTAssertThrowsError(try request([.radical(index: nil, radicand: negative)]))
    }

    func testRootRequiresProvablyPositiveRadicand() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let positive: [FormulaNode] = [square, .operatorSymbol("+"), .number("1")]
        let root = FormulaNode.radical(index: nil, radicand: positive)
        XCTAssertEqual(try request([root]).expression, "(((x^2)+1)^(1/2))")
        XCTAssertEqual(try request([.radical(index: [.number("3")], radicand: positive)]).expression, "(((x^2)+1)^(1/3))")
        XCTAssertEqual(try request([.radical(index: nil, radicand: [.power([.variable("e")], [x])])]).expression, "((E^x)^(1/2))")
        XCTAssertEqual(try request([.log(base: nil, argument: [root])]).expression, "log((((x^2)+1)^(1/2)))")
        let rejected: [FormulaNode] = [
            .radical(index: nil, radicand: [x]), .radical(index: nil, radicand: [square]),
            .radical(index: nil, radicand: [.number("0")]),
            .radical(index: [.number("0")], radicand: positive),
            .radical(index: [.number("17")], radicand: positive),
            .radical(index: [.variable("x")], radicand: positive)
        ]
        for node in rejected { XCTAssertThrowsError(try request([node]), "\(node)") }
    }

    func testUnsupportedAndIncompleteInput() {
        let rejected: [[FormulaNode]] = [
            [.variable("y")], [.function("tan", [.variable("x")], close: .real)],
            [.variable("x"), .operatorSymbol("/"), .variable("x")],
            [.fraction([.variable("x")], [.number("0")])],
            [.power([.variable("x")], [.number("17")])],
            [.number("1"), .operatorSymbol("!")]
        ]
        for body in rejected { XCTAssertThrowsError(try request(body), "\(body)") }
        XCTAssertThrowsError(try request([])) { XCTAssertEqual($0 as? SymbolicDerivativeRequest.Failure, .incomplete) }
        XCTAssertThrowsError(try request([.variable("x"), .operatorSymbol("+")])) { XCTAssertEqual($0 as? SymbolicDerivativeRequest.Failure, .incomplete) }
        let otherVariable = EditorSnapshot(expression: [.derivative(variable: "t", body: [.variable("t")])], cursor: Cursor())
        XCTAssertThrowsError(try SymbolicDerivativeRequest.compile(otherVariable))
    }

    func testBoundsAndEditorInput() throws {
        var editor = MathEditor()
        ["derivative", "x", "sq"].forEach { editor.input($0) }
        XCTAssertEqual(try SymbolicDerivativeRequest.compile(editor.snapshot).expression, "(x^2)")
        XCTAssertThrowsError(try request(Array(repeating: .variable("x"), count: 513))) {
            XCTAssertEqual($0 as? SymbolicDerivativeRequest.Failure, .tooComplex)
        }
    }
}
