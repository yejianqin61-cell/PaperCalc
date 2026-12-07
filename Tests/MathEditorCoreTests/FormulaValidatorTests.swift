import XCTest
@testable import MathEditorCore

final class FormulaValidatorTests: XCTestCase {
    private func validate(_ nodes: [FormulaNode]) -> [FormulaDiagnostic] {
        FormulaValidator.validate(EditorSnapshot(expression: nodes, cursor: Cursor()))
    }

    func testMissingOperandsInOperatorSequences() {
        let bad: [([FormulaNode], Int)] = [
            ([.operatorSymbol("*"), .number("2")], 0),
            ([.number("1"), .operatorSymbol("+"), .operatorSymbol("/"), .number("2")], 2),
            ([.operatorSymbol("!"), .number("1")], 0),
            ([.number("1"), .operatorSymbol("mod"), .operatorSymbol("-")], 3)
        ]
        for (nodes, position) in bad {
            XCTAssertEqual(validate(nodes).first?.kind, .missingOperand)
            XCTAssertEqual(validate(nodes).first?.cursor, Cursor(path: [], position: position))
        }
        let good: [[FormulaNode]] = [
            [.operatorSymbol("-"), .operatorSymbol("-"), .number("2")],
            [.number("1"), .operatorSymbol("*"), .operatorSymbol("-"), .number("2")],
            [.number("3"), .operatorSymbol("!"), .operatorSymbol("%")],
            [.number("2"), .paren([.number("3")], close: .real)]
        ]
        for nodes in good { XCTAssertTrue(validate(nodes).isEmpty, "\(nodes)") }
        let nested = validate([.fraction([.number("1")], [.operatorSymbol("*"), .number("2")])])
        XCTAssertEqual(nested.first?.cursor, Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 0))
    }

    func testIncompleteDecimalCanBeLocatedAndCompleted() {
        for text in ["", "."] {
            let result = validate([.number(text)])
            XCTAssertEqual(result.first?.kind, .missingOperand)
            XCTAssertEqual(result.first?.cursor, Cursor(path: [], position: 1))
        }
        let nested = validate([.fraction([.number("1")], [.number(".")])])
        XCTAssertEqual(nested.first?.cursor, Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 1))
        for text in [".5", "1.", "0.0"] { XCTAssertTrue(validate([.number(text)]).isEmpty) }
    }

    func testZeroPositivePowerAsDivisor() {
        for exponent in ["1", "2", "10"] {
            let power = FormulaNode.power([.number("0")], [.number(exponent)])
            XCTAssertEqual(validate([.number("1"), .operatorSymbol("/"), power]).first?.kind, .zeroDenominator)
            XCTAssertEqual(validate([.fraction([.number("1")], [power])]).first?.kind, .zeroDenominator)
            XCTAssertEqual(validate([.number("1"), .operatorSymbol("mod"), power]).first?.kind, .zeroDivisor)
        }
        for exponent: [FormulaNode] in [[.number("0")], [.variable("x")], [.operatorSymbol("-"), .number("1")]] {
            let power = FormulaNode.power([.number("0")], exponent)
            let result = validate([.number("1"), .operatorSymbol("/"), power])
            XCTAssertFalse(result.contains { $0.kind == .zeroDenominator && $0.cursor.path.isEmpty })
        }
        let factorial = FormulaNode.power([.number("0"), .operatorSymbol("!")], [.number("2")])
        XCTAssertTrue(validate([.number("1"), .operatorSymbol("/"), factorial]).isEmpty)
    }

    func testZeroToNegativePowerIsDiagnosedConservatively() {
        let bad: [[FormulaNode]] = [
            [.power([.number("0")], [.operatorSymbol("-"), .number("1")])],
            [.power([.number("0.00")], [.operatorSymbol("-"), .number("0.5")])],
            [.power([.fraction([.number("0")], [.number("3")])], [.operatorSymbol("-"), .number("2")])]
        ]
        for nodes in bad {
            let result = validate(nodes)
            XCTAssertEqual(result.first?.kind, .zeroDenominator)
            XCTAssertEqual(result.first?.cursor, Cursor(path: [CursorPath(atom: 0, slot: .exponent)], position: 0))
        }
        let good: [[FormulaNode]] = [
            [.power([.number("0")], [.number("0")])],
            [.power([.number("0")], [.number("2")])],
            [.power([.number("2")], [.operatorSymbol("-"), .number("1")])],
            [.power([.variable("x")], [.operatorSymbol("-"), .number("1")])]
        ]
        for nodes in good { XCTAssertTrue(validate(nodes).isEmpty, "\(nodes)") }
        let bound = EditorSnapshot(expression: [.power([.variable("A")], [.variable("B")])], cursor: Cursor())
        XCTAssertEqual(FormulaValidator.validate(bound, bindings: ["A": "0", "B": "-1"]).first?.kind, .zeroDenominator)
        XCTAssertTrue(FormulaValidator.validate(bound, bindings: ["A": "1", "B": "-1"]).isEmpty)
    }

    func testNegativeBaseFractionalExponentUsesReducedDenominator() {
        func power(_ numerator: String, _ denominator: String) -> [FormulaNode] {
            [.power([.operatorSymbol("-"), .number("8")], [.fraction([.number(numerator)], [.number(denominator)])])]
        }
        for (n, d) in [("1", "2"), ("3", "4"), ("2", "4")] {
            let result = validate(power(n, d))
            XCTAssertEqual(result.first?.kind, .invalidDomain)
            XCTAssertEqual(result.first?.cursor, Cursor(path: [CursorPath(atom: 0, slot: .exponent)], position: 0))
        }
        for (n, d) in [("1", "3"), ("2", "6"), ("4", "2")] {
            XCTAssertTrue(validate(power(n, d)).isEmpty)
        }
        XCTAssertTrue(validate([.power([.number("8")], [.fraction([.number("1")], [.number("2")])])]).isEmpty)
        XCTAssertTrue(validate([.power([.operatorSymbol("-"), .number("8")], [.variable("x")])]).isEmpty)
    }

    func testNegativeBaseFractionalExponentWithBindings() {
        let snapshot = EditorSnapshot(expression: [.power([.variable("A")], [.variable("B")])], cursor: Cursor())
        for exponent in ["1/2", "2/4", "-3/4"] {
            let result = FormulaValidator.validate(snapshot, bindings: ["A": "-8", "B": exponent])
            XCTAssertEqual(result.first?.kind, .invalidDomain, exponent)
            XCTAssertEqual(result.first?.cursor, Cursor(path: [CursorPath(atom: 0, slot: .exponent)], position: 0))
        }
        for exponent in ["1/3", "2/6", "4/2", "≈0.5", "18446744073709551616/2"] {
            XCTAssertTrue(FormulaValidator.validate(snapshot, bindings: ["A": "-8", "B": exponent]).isEmpty, exponent)
        }
        XCTAssertTrue(FormulaValidator.validate(snapshot, bindings: ["A": "8", "B": "1/2"]).isEmpty)
        XCTAssertTrue(FormulaValidator.validate(snapshot, bindings: ["A": "-8"]).isEmpty)
    }

    func testFractionIntegerClassificationInDomainChecks() {
        func fraction(_ a: String, _ b: String) -> FormulaNode { .fraction([.number(a)], [.number(b)]) }
        let bad: [[FormulaNode]] = [
            [.function("tan", [fraction("180", "2")], close: .real)],
            [.radical(index: [fraction("8", "4")], radicand: [.operatorSymbol("-"), .number("1")])],
            [fraction("5", "2"), .operatorSymbol("!")],
            [.number("3"), .operatorSymbol("mod"), fraction("5", "2")]
        ]
        for nodes in bad { XCTAssertEqual(validate(nodes).first?.kind, .invalidDomain, "\(nodes)") }
        let good: [[FormulaNode]] = [
            [.function("tan", [fraction("180", "4")], close: .real)],
            [.radical(index: [fraction("9", "3")], radicand: [.operatorSymbol("-"), .number("1")])],
            [fraction("6", "2"), .operatorSymbol("!")],
            [.number("3"), .operatorSymbol("mod"), fraction("4", "2")],
            [fraction("18446744073709551616", "2"), .operatorSymbol("!")]
        ]
        for nodes in good { XCTAssertTrue(validate(nodes).isEmpty, "\(nodes)") }
    }

    func testMissingStructuredOperandsAndLocations() {
        let examples: [[FormulaNode]] = [
            [.fraction([], [.number("1")])], [.power([.number("2")], [])],
            [.radical(index: nil, radicand: [])], [.function("sin", [], close: .ghost)],
            [.paren([], close: .ghost)]
        ]
        for nodes in examples { XCTAssertEqual(validate(nodes).first?.kind, .missingOperand) }
        let fraction = validate([.fraction([.number("1")], [])])
        XCTAssertEqual(fraction.first?.cursor, Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 0))
        let valid: [[FormulaNode]] = [[], [.number("1")], [.fraction([.number("1")], [.number("2")])], [.function("sin", [.number("1")], close: .ghost)]]
        for nodes in valid {
            XCTAssertTrue(validate(nodes).isEmpty)
        }
    }

    func testLiteralZeroDenominatorAndFalsePositives() {
        for zero in ["0", "0.00", "000"] {
            XCTAssertEqual(validate([.fraction([.number("1")], [.number(zero)])]).first?.kind, .zeroDenominator)
            XCTAssertEqual(validate([.number("1"), .operatorSymbol("/"), .number(zero)]).first?.kind, .zeroDenominator)
        }
        let valid: [[FormulaNode]] = [[.number("1")], [.number("0.01")], [.variable("A")], [.number("0"), .operatorSymbol("+"), .number("1")]]
        for denominator in valid {
            XCTAssertTrue(validate([.fraction([.number("1")], denominator)]).isEmpty)
        }
        let postfixCases: [[FormulaNode]] = [
            [.number("1"), .operatorSymbol("/"), .number("0"), .operatorSymbol("!")],
            [.number("1"), .operatorSymbol("/"), .number("0"), .operatorSymbol("nCr"), .number("0")],
            [.number("1"), .operatorSymbol("/"), .number("0"), .operatorSymbol("nPr"), .number("0")]
        ]
        for nodes in postfixCases { XCTAssertTrue(validate(nodes).isEmpty) }
        let negativeZero: [FormulaNode] = [.number("1"), .operatorSymbol("/"), .operatorSymbol("-"), .number("0")]
        XCTAssertEqual(validate(negativeZero).first?.kind, .zeroDenominator)
    }

    func testPercentOfZeroAsDivisorAndChangingPostfixes() {
        let bad: [[FormulaNode]] = [
            [.number("1"), .operatorSymbol("/"), .number("0"), .operatorSymbol("%")],
            [.number("1"), .operatorSymbol("/"), .operatorSymbol("-"), .number("0"), .operatorSymbol("%"), .operatorSymbol("%")],
            [.number("1"), .operatorSymbol("/"), .number("0.00"), .operatorSymbol("%"), .operatorSymbol("+"), .number("1")]
        ]
        for nodes in bad { XCTAssertEqual(validate(nodes).first?.kind, .zeroDenominator, "\(nodes)") }
        let good: [[FormulaNode]] = [
            [.number("1"), .operatorSymbol("/"), .number("1"), .operatorSymbol("%")],
            [.number("1"), .operatorSymbol("/"), .number("0"), .operatorSymbol("%"), .operatorSymbol("!")],
            [.number("1"), .operatorSymbol("/"), .number("0"), .operatorSymbol("%"), .operatorSymbol("nCr"), .number("0")],
            [.number("1"), .operatorSymbol("/"), .number("0"), .operatorSymbol("!"), .operatorSymbol("%")]
        ]
        for nodes in good { XCTAssertTrue(validate(nodes).isEmpty, "\(nodes)") }
        XCTAssertEqual(validate(bad[1]).first?.cursor, Cursor(position: 3))
    }

    func testPercentOfZeroAsModuloDivisor() {
        let bad: [[FormulaNode]] = [
            [.number("7"), .operatorSymbol("mod"), .number("0"), .operatorSymbol("%")],
            [.number("7"), .operatorSymbol("mod"), .operatorSymbol("-"), .number("0"), .operatorSymbol("%"), .operatorSymbol("%")],
            [.number("7"), .operatorSymbol("mod"), .number("0.00"), .operatorSymbol("%"), .operatorSymbol("+"), .number("1")]
        ]
        for nodes in bad { XCTAssertEqual(validate(nodes).first?.kind, .zeroDivisor, "\(nodes)") }
        XCTAssertEqual(validate(bad[1]).first?.cursor, Cursor(position: 3))
        let good: [[FormulaNode]] = [
            [.number("7"), .operatorSymbol("mod"), .number("100"), .operatorSymbol("%")],
            [.number("7"), .operatorSymbol("mod"), .number("0"), .operatorSymbol("%"), .operatorSymbol("!")],
            [.number("7"), .operatorSymbol("mod"), .number("0"), .operatorSymbol("%"), .operatorSymbol("nCr"), .number("0")]
        ]
        for nodes in good { XCTAssertTrue(validate(nodes).isEmpty, "\(nodes)") }
    }

    func testStructuredDenominatorRecognizesZeroPercent() {
        let zeros: [[FormulaNode]] = [
            [.number("0"), .operatorSymbol("%")],
            [.operatorSymbol("-"), .number("0"), .operatorSymbol("%"), .operatorSymbol("%")],
            [.paren([.number("0"), .operatorSymbol("%")], close: .real)]
        ]
        for denominator in zeros {
            let result = validate([.fraction([.number("1")], denominator)])
            XCTAssertEqual(result.first?.kind, .zeroDenominator)
            XCTAssertEqual(result.first?.cursor, Cursor(path: [CursorPath(atom: 0, slot: .denominator)], position: 0))
        }
        let nonzeroOrUnknown: [[FormulaNode]] = [
            [.number("1"), .operatorSymbol("%")],
            [.number("0"), .operatorSymbol("%"), .operatorSymbol("!")],
            [.number("0"), .operatorSymbol("%"), .operatorSymbol("nCr"), .number("0")],
            [.number("0"), .operatorSymbol("%"), .operatorSymbol("+"), .number("1")]
        ]
        for denominator in nonzeroOrUnknown {
            XCTAssertTrue(validate([.fraction([.number("1")], denominator)]).isEmpty, "\(denominator)")
        }
        let negativeExponent: [FormulaNode] = [.operatorSymbol("-"), .number("1")]
        XCTAssertEqual(validate([.power(zeros[0], negativeExponent)]).first?.kind, .zeroDenominator)
        XCTAssertTrue(validate([.power(nonzeroOrUnknown[1], negativeExponent)]).isEmpty)
    }

    func testZeroDivisorAfterRepeatedUnarySigns() {
        for operation in ["/", "mod"] {
            let expected: FormulaDiagnostic.Kind = operation == "/" ? .zeroDenominator : .zeroDivisor
            for signs: [FormulaNode] in [[.operatorSymbol("-"), .operatorSymbol("-")], [.operatorSymbol("+"), .operatorSymbol("-")], [.operatorSymbol("-"), .operatorSymbol("+"), .operatorSymbol("-")]] {
                let nodes: [FormulaNode] = [.number("7"), .operatorSymbol(operation)] + signs + [.number("0"), .operatorSymbol("%")]
                XCTAssertEqual(validate(nodes).first?.kind, expected, "\(nodes)")
                XCTAssertEqual(validate(nodes).first?.cursor.position, 2 + signs.count)
            }
            let nonzero: [FormulaNode] = [.number("7"), .operatorSymbol(operation), .operatorSymbol("-"), .operatorSymbol("-"), .number("1")]
            let factorial: [FormulaNode] = [.number("7"), .operatorSymbol(operation), .operatorSymbol("-"), .operatorSymbol("-"), .number("0"), .operatorSymbol("!")]
            let combination: [FormulaNode] = [.number("7"), .operatorSymbol(operation), .operatorSymbol("-"), .operatorSymbol("-"), .number("0"), .operatorSymbol("%"), .operatorSymbol("nCr"), .number("0")]
            for nodes in [nonzero, factorial, combination] { XCTAssertTrue(validate(nodes).isEmpty, "\(nodes)") }
        }
    }

    func testRepeatedUnarySignsOnModuloAndCombinationParameters() {
        let bad: [[FormulaNode]] = [
            [.number("5"), .operatorSymbol("nCr"), .operatorSymbol("-"), .operatorSymbol("-"), .number("6")],
            [.number("5"), .operatorSymbol("nPr"), .operatorSymbol("+"), .operatorSymbol("-"), .number("1")],
            [.number("5"), .operatorSymbol("mod"), .operatorSymbol("-"), .operatorSymbol("-"), .number("0.5")]
        ]
        for nodes in bad {
            XCTAssertEqual(validate(nodes).first?.kind, .invalidDomain, "\(nodes)")
            XCTAssertEqual(validate(nodes).first?.cursor.position, 4)
        }
        let good: [[FormulaNode]] = [
            [.number("5"), .operatorSymbol("nCr"), .operatorSymbol("-"), .operatorSymbol("-"), .number("2")],
            [.number("5"), .operatorSymbol("nPr"), .operatorSymbol("-"), .operatorSymbol("+"), .operatorSymbol("-"), .number("3")],
            [.number("5"), .operatorSymbol("mod"), .operatorSymbol("+"), .operatorSymbol("-"), .number("2")],
            [.number("5"), .operatorSymbol("nCr"), .operatorSymbol("-"), .operatorSymbol("-"), .number("0"), .operatorSymbol("!")]
        ]
        for nodes in good { XCTAssertTrue(validate(nodes).isEmpty, "\(nodes)") }
    }

    func testRepeatedUnarySignsInStructuredArguments() {
        let negative: [FormulaNode] = [.operatorSymbol("-"), .operatorSymbol("+"), .operatorSymbol("-"), .operatorSymbol("-"), .number("1")]
        let positive: [FormulaNode] = [.operatorSymbol("-"), .operatorSymbol("-"), .number("1")]
        let bad: [[FormulaNode]] = [
            [.function("ln", negative, close: .real)],
            [.radical(index: nil, radicand: negative)],
            [.power([.number("0")], negative)]
        ]
        for nodes in bad { XCTAssertFalse(validate(nodes).isEmpty, "\(nodes)") }
        let good: [[FormulaNode]] = [
            [.function("ln", positive, close: .real)],
            [.radical(index: nil, radicand: positive)],
            [.power([.number("0")], positive)],
            [.function("ln", [.operatorSymbol("-"), .number("1"), .operatorSymbol("+"), .number("2")], close: .real)]
        ]
        for nodes in good { XCTAssertTrue(validate(nodes).isEmpty, "\(nodes)") }
    }

    func testRootDomainAndConservativeCases() {
        let bad: [[FormulaNode]] = [
            [.radical(index: nil, radicand: [.operatorSymbol("-"), .number("2")])],
            [.radical(index: [.number("4")], radicand: [.operatorSymbol("-"), .number("1")])],
            [.radical(index: [.number("0")], radicand: [.number("1")])],
            [.radical(index: [.number("1.5")], radicand: [.number("1")])]
        ]
        for nodes in bad { XCTAssertEqual(validate(nodes).first?.kind, .invalidDomain) }
        let good: [[FormulaNode]] = [
            [.radical(index: [.number("3")], radicand: [.operatorSymbol("-"), .number("2")])],
            [.radical(index: nil, radicand: [.number("0")])],
            [.radical(index: nil, radicand: [.variable("x")])],
            [.radical(index: nil, radicand: [.operatorSymbol("-"), .number("2"), .operatorSymbol("+"), .number("3")])]
        ]
        for nodes in good { XCTAssertTrue(validate(nodes).isEmpty) }
    }

    func testLogDomainAndConservativeCases() {
        let bad: [[FormulaNode]] = [
            [.function("ln", [.number("0")], close: .real)],
            [.function("log", [.operatorSymbol("-"), .number("2")], close: .real)],
            [.log(base: [.number("1.0")], argument: [.number("2")])],
            [.log(base: [.operatorSymbol("-"), .number("2")], argument: [.number("2")])]
        ]
        for nodes in bad { XCTAssertEqual(validate(nodes).first?.kind, .invalidDomain) }
        let good: [[FormulaNode]] = [
            [.function("ln", [.number("1")], close: .real)],
            [.log(base: [.number("0.1")], argument: [.number("2")])],
            [.function("ln", [.variable("x")], close: .real)],
            [.function("ln", [.number("0"), .operatorSymbol("+"), .number("1")], close: .real)]
        ]
        for nodes in good { XCTAssertTrue(validate(nodes).isEmpty) }
    }

    func testFactorialDomainAndUnaryPrecedence() {
        let bad: [[FormulaNode]] = [
            [.number("1.5"), .operatorSymbol("!")],
            [.paren([.operatorSymbol("-"), .number("2")], close: .real), .operatorSymbol("!")],
            [.paren([.operatorSymbol("-"), .number("0.1")], close: .real), .operatorSymbol("!")]
        ]
        for nodes in bad { XCTAssertEqual(validate(nodes).first?.kind, .invalidDomain) }
        let good: [[FormulaNode]] = [
            [.number("0"), .operatorSymbol("!")],
            [.operatorSymbol("-"), .number("3"), .operatorSymbol("!")],
            [.number("3.0"), .operatorSymbol("!")],
            [.variable("x"), .operatorSymbol("!")]
        ]
        for nodes in good { XCTAssertTrue(validate(nodes).isEmpty) }
    }

    func testInverseTrigAndHyperbolicDomains() {
        let bad: [[FormulaNode]] = [
            [.function("asin", [.number("1.00001")], close: .real)],
            [.function("acos", [.operatorSymbol("-"), .number("2")], close: .real)],
            [.function("acosh", [.number("0.9")], close: .real)],
            [.function("acosh", [.operatorSymbol("-"), .number("1")], close: .real)],
            [.function("atanh", [.number("1")], close: .real)],
            [.function("atanh", [.operatorSymbol("-"), .number("1")], close: .real)],
            [.function("atanh", [.number("2")], close: .real)]
        ]
        for nodes in bad { XCTAssertEqual(validate(nodes).first?.kind, .invalidDomain, "\(nodes)") }
        let good: [[FormulaNode]] = [
            [.function("asin", [.number("1")], close: .real)],
            [.function("acos", [.operatorSymbol("-"), .number("1")], close: .real)],
            [.function("acosh", [.number("1")], close: .real)],
            [.function("acosh", [.number("1.01")], close: .real)],
            [.function("atanh", [.number("0")], close: .real)],
            [.function("atanh", [.operatorSymbol("-"), .number("0.999")], close: .real)],
            [.function("asin", [.variable("x")], close: .real)]
        ]
        for nodes in good { XCTAssertTrue(validate(nodes).isEmpty, "\(nodes)") }
    }

    func testTangentDegreePolesAndMode() {
        for text in ["90", "270", "450", "18" + String(repeating: "0", count: 120) + "90"] {
            let nodes: [FormulaNode] = [.function("tan", [.number(text)], close: .real)]
            XCTAssertEqual(validate(nodes).first?.kind, .invalidDomain, text)
        }
        for text in ["0", "89.999", "91", "180"] {
            XCTAssertTrue(validate([.function("tan", [.number(text)], close: .real)]).isEmpty, text)
        }
        let snapshot = EditorSnapshot(expression: [.function("tan", [.number("90")], close: .real)], cursor: Cursor())
        XCTAssertTrue(FormulaValidator.validate(snapshot, degrees: false).isEmpty)
    }

    func testBoundExactVariableDiagnosticsUseOriginalLocation() {
        let snapshot = EditorSnapshot(expression: [.function("tan", [.variable("A")], close: .real)], cursor: Cursor())
        let result = FormulaValidator.validate(snapshot, degrees: true, bindings: ["A": "90"])
        XCTAssertEqual(result.first?.kind, .invalidDomain)
        XCTAssertEqual(result.first?.cursor, Cursor(path: [CursorPath(atom: 0, slot: .argument)], position: 0))
        XCTAssertTrue(FormulaValidator.validate(snapshot, degrees: false, bindings: ["A": "90"]).isEmpty)
        XCTAssertTrue(FormulaValidator.validate(snapshot, degrees: true, bindings: ["A": "≈90"]).isEmpty)
        XCTAssertEqual(FormulaValidator.validate(snapshot, degrees: true, bindings: ["A": "180/2"]).first?.kind, .invalidDomain)
        let cases: [(String, String)] = [("asin", "2"), ("acos", "-2"), ("acosh", "-1"), ("atanh", "1")]
        for (name, value) in cases {
            let input = EditorSnapshot(expression: [.function(name, [.variable("A")], close: .real)], cursor: Cursor())
            XCTAssertEqual(FormulaValidator.validate(input, bindings: ["A": value]).first?.kind, .invalidDomain)
        }
        let symbolic = EditorSnapshot(expression: [.function("asin", [.variable("x")], close: .real)], cursor: Cursor())
        XCTAssertTrue(FormulaValidator.validate(symbolic, bindings: ["x": "2"]).isEmpty)
        let negative = EditorSnapshot(expression: [.function("tan", [.operatorSymbol("-"), .number("90")], close: .real)], cursor: Cursor())
        XCTAssertEqual(FormulaValidator.validate(negative).first?.kind, .invalidDomain)
    }

    func testComplexityLimitsAreExplicitAndLocateable() {
        let within = EditorSnapshot(expression: Array(repeating: .number("1"), count: 4096), cursor: Cursor())
        XCTAssertTrue(FormulaValidator.validate(within).isEmpty)
        let wide = EditorSnapshot(expression: Array(repeating: .number("1"), count: 4097), cursor: Cursor())
        XCTAssertEqual(FormulaValidator.validate(wide).first?.kind, .tooComplex)
        let long = EditorSnapshot(expression: [.number(String(repeating: "0", count: 8193))], cursor: Cursor())
        XCTAssertEqual(FormulaValidator.validate(long).first?.kind, .tooComplex)
        var node: FormulaNode = .number("1")
        for _ in 0..<64 { node = .paren([node], close: .real) }
        XCTAssertEqual(validate([node]).first?.kind, .tooComplex)
        let nested: [FormulaNode] = [
            .integral(lower: [], upper: [], body: [node], variable: "x"),
            .sum(lower: [], upper: [], body: [node]),
            .derivative(variable: "x", body: [node])
        ]
        for expression in nested { XCTAssertEqual(validate([expression]).first?.kind, .tooComplex) }
        XCTAssertTrue(validate([.number(String(repeating: "0", count: 8192))]).isEmpty)
        XCTAssertEqual(validate([.function(String(repeating: "f", count: 8193), [.number("1")], close: .real)]).first?.kind, .tooComplex)
    }

    func testRadianTangentPiPolesAndSafeCases() {
        let pi: FormulaNode = .variable("pi")
        let poles: [[FormulaNode]] = [
            [pi, .operatorSymbol("/"), .number("2")],
            [.operatorSymbol("-"), pi, .operatorSymbol("/"), .number("2")],
            [.number("3"), pi, .operatorSymbol("/"), .number("2")],
            [.fraction([.number("5"), pi], [.number("2")])],
            [pi, .operatorSymbol("/"), .number("2"), .operatorSymbol("+"), pi]
        ]
        for argument in poles {
            let snapshot = EditorSnapshot(expression: [.function("tan", argument, close: .real)], cursor: Cursor())
            let result = FormulaValidator.validate(snapshot, degrees: false)
            XCTAssertEqual(result.first?.kind, .invalidDomain, "\(argument)")
            XCTAssertEqual(result.first?.cursor, Cursor(path: [CursorPath(atom: 0, slot: .argument)], position: 0))
            XCTAssertTrue(FormulaValidator.validate(snapshot, degrees: true).isEmpty)
        }
        let safe: [[FormulaNode]] = [[pi], [.number("2"), pi], [pi, .operatorSymbol("/"), .number("3")],
            [pi, .operatorSymbol("/"), .number("2"), .operatorSymbol("+"), .number("1")],
            [.number("0.499999"), pi], [.variable("x")]]
        for argument in safe {
            XCTAssertTrue(FormulaValidator.validate(EditorSnapshot(expression: [.function("tan", argument, close: .real)], cursor: Cursor()), degrees: false).isEmpty, "\(argument)")
        }
    }

    func testRadianTangentAgainstRationalPoleCriterion() {
        for numerator in -50...50 {
            for denominator in 1...20 {
                let sign: [FormulaNode] = numerator < 0 ? [.operatorSymbol("-")] : []
                let argument = sign + [.number(String(abs(numerator))), .variable("pi"), .operatorSymbol("/"), .number(String(denominator))]
                let snapshot = EditorSnapshot(expression: [.function("tan", argument, close: .real)], cursor: Cursor())
                let doubled = numerator * 2
                let expected = doubled % denominator == 0 && (doubled / denominator) % 2 != 0
                XCTAssertEqual(FormulaValidator.validate(snapshot, degrees: false).contains(where: { $0.kind == .invalidDomain }), expected, "\(numerator)/\(denominator)")
            }
        }
    }

    func testRadianPoleValidationRespectsComplexityLimit() {
        var argument: [FormulaNode] = []
        for _ in 0..<130 { argument += [.number("0"), .operatorSymbol("+")] }
        argument += [.variable("pi"), .operatorSymbol("/"), .number("2")]
        let snapshot = EditorSnapshot(expression: [.function("tan", argument, close: .real)], cursor: Cursor())
        XCTAssertTrue(FormulaValidator.validate(snapshot, degrees: false).isEmpty)
    }

    func testRadianTangentWithBoundVariable() {
        let argument: [FormulaNode] = [.variable("A"), .variable("pi")]
        let snapshot = EditorSnapshot(expression: [.function("tan", argument, close: .real)], cursor: Cursor())
        XCTAssertEqual(FormulaValidator.validate(snapshot, degrees: false, bindings: ["A": "1/2"]).first?.kind, .invalidDomain)
        XCTAssertEqual(FormulaValidator.validate(snapshot, degrees: false, bindings: ["A": "-3/2"]).first?.kind, .invalidDomain)
        XCTAssertTrue(FormulaValidator.validate(snapshot, degrees: false, bindings: ["A": "1/3"]).isEmpty)
        XCTAssertTrue(FormulaValidator.validate(snapshot, degrees: false, bindings: ["A": "≈0.5"]).isEmpty)
        XCTAssertTrue(FormulaValidator.validate(snapshot, degrees: true, bindings: ["A": "1/2"]).isEmpty)
    }

    func testBoundExactFractionDomainsAndZeroDivisors() {
        func diagnostic(_ name: String, _ value: String) -> [FormulaDiagnostic] {
            let snapshot = EditorSnapshot(expression: [.function(name, [.variable("A")], close: .real)], cursor: Cursor())
            return FormulaValidator.validate(snapshot, bindings: ["A": value])
        }
        for value in ["3/2", "-100000000000000000001/100000000000000000000", "2/1"] {
            XCTAssertEqual(diagnostic("asin", value).first?.kind, .invalidDomain, value)
        }
        for value in ["1/2", "-2/2", "99999999999999999999/100000000000000000000"] {
            XCTAssertTrue(diagnostic("asin", value).isEmpty, value)
        }
        for value in ["1/2", "-2/1", "0/3"] { XCTAssertEqual(diagnostic("acosh", value).first?.kind, .invalidDomain, value) }
        for value in ["3/2", "2/2", "100000000000000000001/100000000000000000000"] { XCTAssertTrue(diagnostic("acosh", value).isEmpty, value) }
        for value in ["2/2", "-3/2", "100000000000000000001/100000000000000000000"] { XCTAssertEqual(diagnostic("atanh", value).first?.kind, .invalidDomain, value) }
        for value in ["1/2", "-1/3", "0/2"] { XCTAssertTrue(diagnostic("atanh", value).isEmpty, value) }
        let division = EditorSnapshot(expression: [.number("7"), .operatorSymbol("/"), .variable("A")], cursor: Cursor())
        XCTAssertEqual(FormulaValidator.validate(division, bindings: ["A": "0/3"]).first?.kind, .zeroDenominator)
        XCTAssertTrue(FormulaValidator.validate(division, bindings: ["A": "≈0"]).isEmpty)
    }

    func testStructuredFractionDomainsAvoidGuessingIntegrality() {
        let bad: [[FormulaNode]] = [
            [.function("asin", [.fraction([.number("3")], [.number("2")])], close: .real)],
            [.function("ln", [.fraction([.number("0")], [.number("5")])], close: .real)],
            [.radical(index: nil, radicand: [.fraction([.operatorSymbol("-"), .number("1")], [.number("3")])])]
        ]
        for nodes in bad { XCTAssertEqual(validate(nodes).first?.kind, .invalidDomain, "\(nodes)") }
        let good: [[FormulaNode]] = [
            [.function("asin", [.fraction([.number("1")], [.number("2")])], close: .real)],
            [.fraction([.number("4")], [.number("2")]), .operatorSymbol("!"), .operatorSymbol("+"), .number("1")],
            [.fraction([.number("6")], [.number("3")]), .operatorSymbol("nCr"), .number("1")]
        ]
        for nodes in good { XCTAssertTrue(validate(nodes).isEmpty, "\(nodes)") }
    }

    func testNoFalsePositivesAcrossValidFractionOperations() {
        func fraction(_ numerator: Int, _ denominator: Int) -> FormulaNode {
            let top: [FormulaNode] = numerator < 0 ? [.operatorSymbol("-"), .number(String(-numerator))] : [.number(String(numerator))]
            return .fraction(top, [.number(String(denominator))])
        }
        for n in -5...5 {
            for d in 1...5 {
                let left = fraction(n, d)
                let factorial = EditorSnapshot(expression: [left, .operatorSymbol("!")], cursor: Cursor())
                if (try? ExactCalculation.value(for: factorial)) != nil {
                    XCTAssertTrue(FormulaValidator.validate(factorial).isEmpty, "valid factorial \(n)/\(d)")
                }
                for m in -3...3 {
                    for e in 1...3 {
                        for operation in ["mod", "nCr", "nPr"] {
                            let nodes: [FormulaNode] = [left, .operatorSymbol(operation), fraction(m, e)]
                            let snapshot = EditorSnapshot(expression: nodes, cursor: Cursor())
                            if (try? ExactCalculation.value(for: snapshot)) != nil {
                                XCTAssertTrue(FormulaValidator.validate(snapshot).isEmpty, "valid expression: \(nodes)")
                            }
                        }
                    }
                }
            }
        }
    }

    func testModuloLiteralDomainsAndSafeCases() {
        let bad: [[FormulaNode]] = [
            [.number("7"), .operatorSymbol("mod"), .number("0")],
            [.number("7"), .operatorSymbol("mod"), .operatorSymbol("-"), .number("0.0")],
            [.number("7"), .operatorSymbol("mod"), .number("1.5")],
            [.number("1.5"), .operatorSymbol("mod"), .number("2")]
        ]
        for nodes in bad { XCTAssertFalse(validate(nodes).isEmpty) }
        XCTAssertEqual(validate(bad[0]).first?.kind, .zeroDivisor)
        let good: [[FormulaNode]] = [
            [.number("7"), .operatorSymbol("mod"), .number("2")],
            [.operatorSymbol("-"), .number("7"), .operatorSymbol("mod"), .number("3")],
            [.number("1"), .operatorSymbol("mod"), .number("0"), .operatorSymbol("!")],
            [.number("2"), .operatorSymbol("*"), .number("0.5"), .operatorSymbol("mod"), .number("2")],
            [.variable("x"), .operatorSymbol("mod"), .number("2")]
        ]
        for nodes in good { XCTAssertTrue(validate(nodes).isEmpty, "\(nodes)") }
    }

    func testCombinatorialLiteralDomainsAndPrecedence() {
        let bad: [[FormulaNode]] = [
            [.number("2"), .operatorSymbol("nCr"), .number("3")],
            [.operatorSymbol("-"), .number("1"), .operatorSymbol("nPr"), .number("0")],
            [.number("3.5"), .operatorSymbol("nCr"), .number("1")],
            [.number("4"), .operatorSymbol("nPr"), .operatorSymbol("-"), .number("1")],
            [.number("999999999999999999999"), .operatorSymbol("nCr"), .number("1000000000000000000000")]
        ]
        for nodes in bad { XCTAssertEqual(validate(nodes).first?.kind, .invalidDomain, "\(nodes)") }
        let good: [[FormulaNode]] = [
            [.number("5"), .operatorSymbol("nCr"), .number("2")],
            [.number("5"), .operatorSymbol("-"), .number("3"), .operatorSymbol("nCr"), .number("2")],
            [.number("2"), .operatorSymbol("nCr"), .number("1"), .operatorSymbol("nCr"), .number("2")],
            [.number("1"), .operatorSymbol("nCr"), .number("0"), .operatorSymbol("!")],
            [.variable("x"), .operatorSymbol("nCr"), .number("2")]
        ]
        for nodes in good { XCTAssertTrue(validate(nodes).isEmpty, "\(nodes)") }
    }

    func testNoFalsePositivesAcrossValidLiteralExpressions() {
        let numbers = ["0", "1", "2", "3", "0.5", "1.5"]
        for left in numbers {
            for right in numbers {
                let prefixes: [[FormulaNode]] = [
                    [.number(left)], [.operatorSymbol("-"), .number(left)],
                    [.number("2"), .operatorSymbol("*"), .number(left)],
                    [.number("5"), .operatorSymbol("-"), .number(left)],
                    [.paren([.number(left)], close: .real)]
                ]
                let suffixes: [[FormulaNode]] = [
                    [.number(right)], [.operatorSymbol("-"), .number(right)],
                    [.number(right), .operatorSymbol("!")],
                    [.paren([.number(right)], close: .real)]
                ]
                for operation in ["mod", "nCr", "nPr"] {
                    for prefix in prefixes {
                        for suffix in suffixes {
                            let nodes = prefix + [.operatorSymbol(operation)] + suffix
                            let snapshot = EditorSnapshot(expression: nodes, cursor: Cursor())
                            if (try? ExactCalculation.value(for: snapshot)) != nil {
                                XCTAssertTrue(FormulaValidator.validate(snapshot).isEmpty, "Valid expression was diagnosed: \(nodes)")
                            }
                        }
                    }
                }
            }
        }
    }

    func testTrailingOperatorsAndLegalExpressions() {
        for op in ["+", "-", "/", "nCr"] {
            XCTAssertEqual(validate([.number("2"), .operatorSymbol(op)]).first?.kind, .missingOperand)
        }
        let valid: [[FormulaNode]] = [[.number("2")], [.number("2"), .number("3")], [.variable("x"), .operatorSymbol("=")], [.paren([.number("2")], close: .ghost)]]
        for nodes in valid {
            XCTAssertTrue(validate(nodes).isEmpty)
        }
    }
}
