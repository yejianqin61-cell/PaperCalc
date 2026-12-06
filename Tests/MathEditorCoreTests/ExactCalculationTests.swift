import MathEditorCore
import XCTest

final class ExactCalculationTests: XCTestCase {
    func testAddsFractionsEnteredOnTheKeyboard() throws {
        XCTAssertEqual(try calculate(["1", "fraction", "2", "right", "+", "1", "fraction", "3"]), "5/6")
    }

    func testMultiplicationPrecedesAddition() throws {
        XCTAssertEqual(try calculate(["1", "+", "2", "*", "3"]), "7")
    }

    func testImplicitMultiplicationWithGroup() throws {
        XCTAssertEqual(try calculate(["2", "(", "3", "+", "1", ")"]), "8")
    }

    func testZeroAndEmptyDenominatorReportDifferentFailures() {
        XCTAssertThrowsError(try calculate(["1", "fraction", "0"])) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .divisionByZero)
        }
        XCTAssertThrowsError(try calculate(["1", "fraction"])) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .incomplete)
        }
    }

    func testOverflowIsReported() {
        XCTAssertThrowsError(try calculate(["9223372036854775807", "+", "1"])) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .outOfRange)
        }
    }

    func testSameDenominatorSumReducesBeforeIntermediateOverflow() throws {
        func fraction(_ negative: Bool, _ denominator: String) -> FormulaNode {
            let value = FormulaNode.fraction([.number("9223372036854775807")], [.number(denominator)])
            return .paren((negative ? [.operatorSymbol("-")] : []) + [value], close: .real)
        }
        func sum(_ left: FormulaNode, _ right: FormulaNode) throws -> String {
            try ExactCalculation.evaluate(EditorSnapshot(expression: [left, .operatorSymbol("+"), right], cursor: Cursor()))
        }
        XCTAssertEqual(try sum(fraction(false, "2"), fraction(false, "2")), "9223372036854775807")
        XCTAssertEqual(try sum(fraction(true, "2"), fraction(true, "2")), "-9223372036854775807")
        XCTAssertEqual(try sum(fraction(false, "2"), fraction(true, "2")), "0")
        XCTAssertThrowsError(try sum(fraction(false, "3"), fraction(false, "3"))) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .outOfRange)
        }
    }

    func testDifferentDenominatorsCancelBeforeBuildingCommonDenominator() throws {
        func fraction(_ denominator: String, negative: Bool = false) -> FormulaNode {
            let value = FormulaNode.fraction([.number("1")], [.number(denominator)])
            return .paren((negative ? [.operatorSymbol("-")] : []) + [value], close: .real)
        }
        func sum(_ left: FormulaNode, _ right: FormulaNode) throws -> String {
            try ExactCalculation.evaluate(EditorSnapshot(expression: [left, .operatorSymbol("+"), right], cursor: Cursor()))
        }
        XCTAssertEqual(try sum(fraction("6000000000000000000"), fraction("4000000000000000000")), "1/2400000000000000000")
        XCTAssertEqual(try sum(fraction("6000000000000000000", negative: true), fraction("4000000000000000000", negative: true)), "-1/2400000000000000000")
        XCTAssertThrowsError(try sum(fraction("3000000000000000000"), fraction("4000000000000000000"))) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .outOfRange)
        }
    }

    func testDisplaysExactAndRoundedDecimalFromTheSameFraction() throws {
        var editor = MathEditor()
        for key in ["5", "fraction", "6"] {
            editor.input(key)
        }
        let value = try ExactCalculation.value(for: editor.snapshot)
        XCTAssertEqual(value.exact, "5/6")
        XCTAssertEqual(value.decimal, "0.8333333333")

        editor.input("ac")
        for key in ["1", "fraction", "2"] { editor.input(key) }
        XCTAssertEqual(try ExactCalculation.value(for: editor.snapshot).decimal, "0.5")
    }

    func testRoundsToSignificantDigitsAcrossMagnitudeBoundaries() throws {
        let cases: [(numerator: String, denominator: String, digits: Int, expected: String)] = [
            ("1", "3", 30, "0.333333333333333333333333333333"),
            ("1", "30000000000", 10, "0.00000000003333333333"),
            ("99999999999", "1", 10, "100000000000"),
            ("12345678905", "1", 10, "12345678910"),
            ("12345678904", "1", 10, "12345678900"),
            ("-12345678905", "1", 10, "-12345678910"),
            ("19999999999", "20000000000", 10, "1"),
        ]
        for item in cases {
            let snapshot = EditorSnapshot(
                expression: (item.numerator.hasPrefix("-") ? [.operatorSymbol("-")] : []) + [.fraction([.number(String(item.numerator.drop(while: { $0 == "-" })))], [.number(item.denominator)])],
                cursor: Cursor()
            )
            let value = try ExactCalculation.value(for: snapshot)
            XCTAssertEqual(value.decimal(significantDigits: item.digits), item.expected)
        }
    }

    func testRationalDisplayAgainstDecimalReferences() throws {
        struct Example: Decodable { let numerator: String; let denominator: String; let digits: Int; let expected: String }
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/rational-display-reference.json"))
        let examples = try JSONDecoder().decode([Example].self, from: data)
        XCTAssertEqual(examples.count, 624)
        for example in examples {
            let negative = example.numerator.hasPrefix("-")
            let magnitude = negative ? String(example.numerator.dropFirst()) : example.numerator
            let nodes: [FormulaNode] = (negative ? [.operatorSymbol("-")] : []) +
                [.fraction([.number(magnitude)], [.number(example.denominator)])]
            let value = try ExactCalculation.value(for: EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertEqual(value.decimal(significantDigits: example.digits), example.expected,
                           "\(example.numerator)/\(example.denominator), digits=\(example.digits)")
        }
    }

    func testDecimalLiteralsAreExact() throws {
        XCTAssertEqual(try calculate(["0", ".", "1", "+", "0", ".", "2"]), "3/10")
        XCTAssertEqual(try calculate([".", "5", "+", "2", "."]), "5/2")
        XCTAssertThrowsError(try calculate(["."])) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .incomplete)
        }
    }

    func testIntegerPowerSupportsNegativeExponents() throws {
        XCTAssertEqual(try calculate(["2", "pow", "-", "3"]), "1/8")
        XCTAssertEqual(try calculate(["-", "3", "sq"]), "-9")
        XCTAssertThrowsError(try calculate(["0", "pow", "-", "1"])) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .divisionByZero)
        }
        XCTAssertThrowsError(try calculate(["2", "pow", "6", "3"])) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .outOfRange)
        }
    }

    func testRationalRootsAndRealDomain() throws {
        XCTAssertEqual(try calculate(["sqrt", "4", "fraction", "9"]), "2/3")
        let cubeRoot = EditorSnapshot(
            expression: [.radical(index: [.number("3")], radicand: [.operatorSymbol("-"), .number("8")])],
            cursor: Cursor()
        )
        XCTAssertEqual(try ExactCalculation.evaluate(cubeRoot), "-2")
        XCTAssertThrowsError(try calculate(["sqrt", "-", "4"])) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .undefined)
        }
        XCTAssertThrowsError(try calculate(["sqrt", "2"])) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .unsupported)
        }
    }

    func testPercentageExamplesFromNumericReferenceBank() throws {
        XCTAssertEqual(try calculate(["2", "0", "0", "*", "1", "5", "%"]), "30")
        XCTAssertEqual(try calculate(["8", "0", "/", "5", "0", "%"]), "160")
        XCTAssertEqual(try calculate(["5", "%", "+", "5", "%"]), "1/10")
        XCTAssertEqual(try calculate(["1", "2", ".", "5", "%"]), "1/8")
        XCTAssertEqual(try calculate(["(", "5", "0", "+", "1", "0", ")", "%", "*", "2", "0"]), "12")
        XCTAssertThrowsError(try calculate(["%"]))
    }

    func testPercentageReferenceBankThroughEditor() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/numeric_cases.json"))
        let payload = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let cases = try XCTUnwrap(payload["cases"] as? [[String: Any]])
            .filter { $0["category"] as? String == "percent" }
        XCTAssertEqual(cases.count, 20)
        for item in cases {
            let expression = try XCTUnwrap(item["expression"] as? String)
            let expected = try XCTUnwrap(item["expected"] as? String)
            var editor = MathEditor()
            for key in expression.map(String.init) { editor.input(key) }
            let result = try ExactCalculation.value(for: editor.snapshot)
            XCTAssertEqual(
                Decimal(string: result.decimal(significantDigits: 30)),
                Decimal(string: expected),
                expression
            )
        }
    }

    func testFactorialAndPostfixPrecedence() throws {
        XCTAssertEqual(try calculate(["0", "!"]), "1")
        XCTAssertEqual(try calculate(["5", "!"]), "120")
        XCTAssertEqual(try calculate(["5", "!", "%"]), "6/5")
        XCTAssertEqual(try calculate(["-", "3", "!"]), "-6")
        XCTAssertEqual(try calculate(["2", "0", "!"]), "2432902008176640000")
        XCTAssertThrowsError(try calculate(["2", "1", "!"])) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .outOfRange)
        }
        XCTAssertThrowsError(try calculate(["(", "-", "3", ")", "!"])) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .undefined)
        }
        XCTAssertThrowsError(try calculate(["2", ".", "5", "!"])) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .undefined)
        }
    }

    func testFactorialReferenceBankWithinCurrentIntegerRange() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("tests-spec/numeric/numeric_cases.json"))
        let payload = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let cases = try XCTUnwrap(payload["cases"] as? [[String: Any]])
            .filter { $0["category"] as? String == "factorial" }
        XCTAssertEqual(cases.count, 20)
        var passed = 0
        var outOfRange = 0
        for item in cases {
            let expression = try XCTUnwrap(item["expression"] as? String)
            let expected = try XCTUnwrap(item["expected"] as? String)
            let number = try XCTUnwrap(Int(expression.dropLast()))
            if number <= 20 {
                XCTAssertEqual(try calculate(expression.map(String.init)), expected, expression)
                passed += 1
            } else {
                XCTAssertThrowsError(try calculate(expression.map(String.init)), expression) {
                    XCTAssertEqual($0 as? ExactCalculation.Failure, .outOfRange)
                }
                outOfRange += 1
            }
        }
        XCTAssertEqual(passed, 14)
        XCTAssertEqual(outOfRange, 6)
    }

    func testAbsoluteValueWithNestedExpressionsAndErrors() throws {
        XCTAssertEqual(try calculate(["abs", "-", "3", "abs"]), "3")
        XCTAssertEqual(try calculate(["abs", "-", "3", "fraction", "4", "right", "abs"]), "3/4")
        XCTAssertEqual(try calculate(["2", "*", "abs", "-", "3", "abs"]), "6")
        XCTAssertEqual(try calculate(["abs", "-", "1", "+", "3", "abs"]), "2")
        XCTAssertEqual(try calculate(["abs", "5", "!", "abs"]), "120")
        XCTAssertThrowsError(try calculate(["abs"])) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .incomplete)
        }
        XCTAssertThrowsError(try calculate(["abs", "1", "fraction", "0"])) {
            XCTAssertEqual($0 as? ExactCalculation.Failure, .divisionByZero)
        }
    }

    private func calculate(_ keys: [String]) throws -> String {
        var editor = MathEditor()
        for key in keys {
            editor.input(key)
        }
        return try ExactCalculation.evaluate(editor.snapshot)
    }
}
