import XCTest
@testable import MathEditorCore

final class LinearEquationRequestTests: XCTestCase {
    func testTenthsScaleBothSidesIncludingImplicitCoefficients() throws {
        let cases: [([FormulaNode], String)] = [
            ([.number("0.5"), .variable("x"), .operatorSymbol("+"), .number("1"), .operatorSymbol("="), .number("2")], "2"),
            ([.variable("x"), .operatorSymbol("+"), .number("0.5"), .operatorSymbol("="), .number("1")], "1/2"),
            ([.variable("x"), .operatorSymbol("="), .number("0.5"), .variable("x"), .operatorSymbol("+"), .number("1")], "2"),
            ([.number("0.1"), .variable("x"), .operatorSymbol("="), .number("0.3")], "3")
        ]
        for (nodes, expected) in cases {
            let request = try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertEqual(request.root, expected)
            XCTAssertTrue(request.steps[0].contains("乘以 10"))
        }
        let identity: [FormulaNode] = [.number("0.0"), .variable("x"), .operatorSymbol("+"), .number("0.5"), .operatorSymbol("="), .number("0.5")]
        let classification = try DegenerateLinearEquation.classify(EditorSnapshot(expression: identity, cursor: Cursor()))
        XCTAssertEqual(classification.result, "无穷多解")
        XCTAssertTrue(classification.steps[0].contains("乘以 10"))
        for nodes: [FormulaNode] in [[.number("0.001"), .variable("x"), .operatorSymbol("="), .number("1")], [.number("0.5"), .variable("x"), .operatorSymbol("="), .number("10000")]] {
            XCTAssertThrowsError(try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor())))
        }
    }
    func testScalarLeftDegenerateExplanationShowsTransformations() throws {
        for (left, right, expected) in [("3", "3", "无穷多解"), ("3", "4", "无解"), ("0.25", "0.25", "无穷多解"), ("0.25", "0.50", "无解")] {
            let nodes: [FormulaNode] = [.number(left), .operatorSymbol("="), .number("0"), .variable("x"), .operatorSymbol("+"), .number(right)]
            let result = try DegenerateLinearEquation.classify(EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertEqual(result.result, expected)
            let swapIndex = left.contains(".") ? 1 : 0
            XCTAssertTrue(result.steps[swapIndex].contains("交换"))
            if swapIndex == 1 { XCTAssertTrue(result.steps[0].contains("乘以 100")) }
            XCTAssertTrue(result.steps[swapIndex + 1].contains("两边减去 0x"))
        }
    }
    func testScalarOnLeftCanBeSwappedSafely() throws {
        let nodes: [FormulaNode] = [.number("3"), .operatorSymbol("="), .number("1"), .operatorSymbol("+"), .number("2"), .variable("x")]
        let snapshot = EditorSnapshot(expression: nodes, cursor: Cursor())
        let request = try LinearEquationRequest.compile(snapshot)
        XCTAssertEqual(request.root, "1")
        XCTAssertTrue(request.steps[0].contains("交换"))
        XCTAssertEqual(try request.verifiedResult(roots: ["1"]), "x = 1")
        let identity: [FormulaNode] = [.number("3"), .operatorSymbol("="), .number("0"), .variable("x"), .operatorSymbol("+"), .number("3")]
        XCTAssertEqual(try DegenerateLinearEquation.classify(EditorSnapshot(expression: identity, cursor: Cursor())).result, "无穷多解")
        let invalid: [FormulaNode] = [.number("3"), .operatorSymbol("="), .number("7")]
        XCTAssertThrowsError(try LinearEquationRequest.compile(EditorSnapshot(expression: invalid, cursor: Cursor())))
    }
    func testLeftConstantBeforeVariableTerm() throws {
        let nodes: [FormulaNode] = [.number("3"), .operatorSymbol("+"), .number("2"), .variable("x"), .operatorSymbol("="), .number("7")]
        let request = try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
        XCTAssertEqual(request.root, "2")
        XCTAssertEqual(try request.verifiedResult(roots: ["2"]), "x = 2")
        let negative: [FormulaNode] = [.operatorSymbol("-"), .number("3"), .operatorSymbol("-"), .variable("x"), .operatorSymbol("="), .number("1")]
        XCTAssertEqual(try LinearEquationRequest.compile(EditorSnapshot(expression: negative, cursor: Cursor())).root, "-4")
        let same: [FormulaNode] = [.number("3"), .operatorSymbol("+"), .variable("x"), .operatorSymbol("="), .variable("x"), .operatorSymbol("+"), .number("3")]
        XCTAssertEqual(try DegenerateLinearEquation.classify(EditorSnapshot(expression: same, cursor: Cursor())).result, "无穷多解")
        for invalid: [FormulaNode] in [[.number("3"), .operatorSymbol("+"), .number("2"), .operatorSymbol("="), .number("7")], [.number("3"), .operatorSymbol("+"), .operatorSymbol("*"), .variable("x"), .operatorSymbol("="), .number("7")]] {
            let snapshot = EditorSnapshot(expression: invalid, cursor: Cursor())
            XCTAssertThrowsError(try LinearEquationRequest.compile(snapshot))
            XCTAssertThrowsError(try DegenerateLinearEquation.classify(snapshot))
        }
    }
    func testRightConstantBeforeVariableTerm() throws {
        let nodes: [FormulaNode] = [.number("2"), .variable("x"), .operatorSymbol("+"), .number("1"), .operatorSymbol("="), .number("3"), .operatorSymbol("-"), .variable("x")]
        let request = try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
        XCTAssertEqual(request.root, "2/3")
        XCTAssertEqual(try request.verifiedResult(roots: ["2/3"]), "x = 2/3")
        let degenerate: [FormulaNode] = [.variable("x"), .operatorSymbol("+"), .number("1"), .operatorSymbol("="), .number("1"), .operatorSymbol("+"), .variable("x")]
        XCTAssertEqual(try DegenerateLinearEquation.classify(EditorSnapshot(expression: degenerate, cursor: Cursor())).result, "无穷多解")
        for suffix: [FormulaNode] in [[.operatorSymbol("+"), .number("2")], [.operatorSymbol("-"), .operatorSymbol("*"), .variable("x")], [.operatorSymbol("+"), .variable("y")]] {
            let invalid: [FormulaNode] = [.variable("x"), .operatorSymbol("="), .number("3")] + suffix
            let snapshot = EditorSnapshot(expression: invalid, cursor: Cursor())
            XCTAssertThrowsError(try LinearEquationRequest.compile(snapshot))
            XCTAssertThrowsError(try DegenerateLinearEquation.classify(snapshot))
        }
    }
    func testVariablesOnBothSidesAndDegenerateCases() throws {
        let nodes: [FormulaNode] = [.number("2"), .variable("x"), .operatorSymbol("+"), .number("1"), .operatorSymbol("="), .variable("x"), .operatorSymbol("+"), .number("3")]
        let request = try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
        XCTAssertEqual(request.root, "2")
        XCTAssertEqual(try request.verifiedResult(roots: ["2"]), "x = 2")
        for (rightConstant, expected) in [(1, "无穷多解"), (3, "无解")] {
            let same: [FormulaNode] = [.variable("x"), .operatorSymbol("+"), .number("1"), .operatorSymbol("="), .variable("x"), .operatorSymbol("+"), .number(String(rightConstant))]
            let snapshot = EditorSnapshot(expression: same, cursor: Cursor())
            XCTAssertThrowsError(try LinearEquationRequest.compile(snapshot))
            XCTAssertEqual(try DegenerateLinearEquation.classify(snapshot).result, expected)
        }
        for invalid: [FormulaNode] in [[.variable("x"), .operatorSymbol("="), .number("2"), .operatorSymbol("*")], [.variable("x"), .operatorSymbol("="), .variable("x"), .operatorSymbol("+")], [.variable("x"), .operatorSymbol("="), .variable("x"), .operatorSymbol("*"), .variable("x")]] {
            let snapshot = EditorSnapshot(expression: invalid, cursor: Cursor())
            XCTAssertThrowsError(try LinearEquationRequest.compile(snapshot))
            XCTAssertThrowsError(try DegenerateLinearEquation.classify(snapshot))
        }
    }
    func testTwoDigitDecimalIntegerParts() throws {
        let cases: [([FormulaNode], String)] = [
            ([.number("12.50"), .variable("x"), .operatorSymbol("="), .number("25")], "2"),
            ([.variable("x"), .operatorSymbol("+"), .number("99.99"), .operatorSymbol("="), .number("10.00")], "-8999/100"),
            ([.number("99.99"), .operatorSymbol("="), .number("0.01"), .variable("x")], "9999"),
            ([.number("10.5"), .variable("x"), .operatorSymbol("="), .number("0.21")], "1/50")
        ]
        for (nodes, expected) in cases {
            let request = try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertEqual(request.root, expected)
            XCTAssertTrue(request.steps[0].contains("乘以 100"))
        }
        let nodes: [FormulaNode] = [.number("0.00"), .variable("x"), .operatorSymbol("+"), .number("99.99"), .operatorSymbol("="), .number("99.99")]
        XCTAssertEqual(try DegenerateLinearEquation.classify(EditorSnapshot(expression: nodes, cursor: Cursor())).result, "无穷多解")
        let tooLarge: [FormulaNode] = [.number("10000"), .variable("x"), .operatorSymbol("="), .number("1")]
        XCTAssertThrowsError(try LinearEquationRequest.compile(EditorSnapshot(expression: tooLarge, cursor: Cursor())))
    }
    func testHundredthsAndScalingBoundaries() throws {
        let examples: [([FormulaNode], String)] = [
            ([.number("0.25"), .variable("x"), .operatorSymbol("+"), .number("1"), .operatorSymbol("="), .number("2")], "4"),
            ([.variable("x"), .operatorSymbol("+"), .number("0.25"), .operatorSymbol("="), .number("1")], "3/4"),
            ([.number("1.2"), .variable("x"), .operatorSymbol("="), .number("0.24")], "1/5"),
            ([.number("0.25"), .operatorSymbol("="), .number("1"), .operatorSymbol("+"), .variable("x")], "-3/4")
        ]
        for (nodes, root) in examples {
            let request = try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertEqual(request.root, root)
            XCTAssertTrue(request.steps[0].contains("乘以 100"))
        }
        let degenerate: [FormulaNode] = [.number("0.00"), .variable("x"), .operatorSymbol("+"), .number("0.25"), .operatorSymbol("="), .number("0.25")]
        let result = try DegenerateLinearEquation.classify(EditorSnapshot(expression: degenerate, cursor: Cursor()))
        XCTAssertEqual(result.result, "无穷多解")
        XCTAssertTrue(result.steps[0].contains("乘以 100"))
        for value in ["0.001", "10000.00", "1."] {
            let nodes: [FormulaNode] = [.number(value), .variable("x"), .operatorSymbol("="), .number("1")]
            XCTAssertThrowsError(try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor())))
        }
    }
    func testTwoDigitValuesAndLimits() throws {
        let nodes: [FormulaNode] = [.number("12"), .variable("x"), .operatorSymbol("+"), .number("34"), .operatorSymbol("="), .number("10")]
        let request = try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
        XCTAssertEqual(request.root, "-2")
        XCTAssertEqual(try request.verifiedResult(roots: ["-2"]), "x = -2")
        let zero: [FormulaNode] = [.number("00"), .variable("x"), .operatorSymbol("-"), .number("12"), .operatorSymbol("="), .operatorSymbol("-"), .number("12")]
        XCTAssertEqual(try DegenerateLinearEquation.classify(EditorSnapshot(expression: zero, cursor: Cursor())).result, "无穷多解")
        let tooLarge: [FormulaNode] = [.number("10000"), .variable("x"), .operatorSymbol("="), .number("1")]
        XCTAssertThrowsError(try LinearEquationRequest.compile(EditorSnapshot(expression: tooLarge, cursor: Cursor())))
    }
    func testNestedConstantDivisionInLinearEquation() throws {
        let x = FormulaNode.variable("x")
        func group(_ nodes: [FormulaNode]) -> FormulaNode { .paren(nodes, close: .real) }
        let cases: [([FormulaNode], String)] = [
            ([x, .operatorSymbol("+"), group([x, .operatorSymbol("/"), .number("2")]), .operatorSymbol("="), .number("3")], "2"),
            ([x, .operatorSymbol("+"), group([.fraction([.number("1")], [.number("2")])]), .operatorSymbol("="), .number("3")], "5/2")
        ]
        for (nodes, expected) in cases {
            let request = try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertEqual(request.root, expected)
            XCTAssertEqual(try request.verifiedResult(roots: [expected]), "x = \(expected)")
        }
        let bad: [FormulaNode] = [x, .operatorSymbol("+"), group([.fraction([.number("1")], [x])]), .operatorSymbol("="), .number("3")]
        XCTAssertThrowsError(try LinearEquationRequest.compile(EditorSnapshot(expression: bad, cursor: Cursor())))
        let zero: [FormulaNode] = [x, .operatorSymbol("+"), group([.fraction([x], [.number("0")])]), .operatorSymbol("="), .number("3")]
        XCTAssertThrowsError(try LinearEquationRequest.compile(EditorSnapshot(expression: zero, cursor: Cursor())))
    }
    func testLinearEquationWithConstantDenominator() throws {
        let x = FormulaNode.variable("x")
        let cases: [([FormulaNode], String)] = [
            ([x, .operatorSymbol("/"), .number("2"), .operatorSymbol("="), .number("3")], "6"),
            ([.fraction([x, .operatorSymbol("+"), .number("1")], [.number("2")]), .operatorSymbol("="), .number("3")], "5"),
            ([.fraction([.number("1")], [.number("2")]), x, .operatorSymbol("="), .number("3")], "6"),
            ([.number("3"), .operatorSymbol("="), .fraction([x], [.number("2")])], "6")
        ]
        for (nodes, expected) in cases {
            let request = try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertEqual(request.root, expected)
            XCTAssertEqual(try request.verifiedResult(roots: [expected]), "x = \(expected)")
        }
        for (constant, expected) in [("1", "无穷多解"), ("2", "无解")] {
            let fraction = FormulaNode.fraction([x, .operatorSymbol("+"), .number("1")], [.number("2")])
            let nodes: [FormulaNode] = [fraction, .operatorSymbol("="), .fraction([x, .operatorSymbol("+"), .number(constant)], [.number("2")])]
            XCTAssertEqual(try DegenerateLinearEquation.classify(EditorSnapshot(expression: nodes, cursor: Cursor())).result, expected)
        }
        let variableDenominator: [FormulaNode] = [.fraction([.number("1")], [x]), .operatorSymbol("="), .number("2")]
        XCTAssertThrowsError(try LinearEquationRequest.compile(EditorSnapshot(expression: variableDenominator, cursor: Cursor())))
        let zeroDenominator: [FormulaNode] = [.fraction([x], [.number("0")]), .operatorSymbol("="), .number("2")]
        XCTAssertThrowsError(try LinearEquationRequest.compile(EditorSnapshot(expression: zeroDenominator, cursor: Cursor())))
    }
    func testNestedScaledGroupsInLinearEquations() throws {
        let x = FormulaNode.variable("x")
        func group(_ nodes: [FormulaNode]) -> FormulaNode { .paren(nodes, close: .real) }
        let scaled = group([.number("2"), group([x, .operatorSymbol("+"), .number("1")])])
        let nodes: [FormulaNode] = [x, .operatorSymbol("+"), scaled, .operatorSymbol("="), .number("8")]
        let request = try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
        XCTAssertEqual(request.root, "2")
        XCTAssertEqual(try request.verifiedResult(roots: ["2"]), "x = 2")
        for (constant, expected) in [("2", "无穷多解"), ("3", "无解")] {
            let degenerate: [FormulaNode] = [x, .operatorSymbol("+"), scaled, .operatorSymbol("="), .number("3"), x, .operatorSymbol("+"), .number(constant)]
            XCTAssertEqual(try DegenerateLinearEquation.classify(EditorSnapshot(expression: degenerate, cursor: Cursor())).result, expected)
        }
        let nonlinear: [FormulaNode] = [x, .operatorSymbol("+"), group([.number("2"), group([.power([x], [.number("2")])])]), .operatorSymbol("="), .number("3")]
        XCTAssertThrowsError(try LinearEquationRequest.compile(EditorSnapshot(expression: nonlinear, cursor: Cursor())))
        let unclosed: [FormulaNode] = [x, .operatorSymbol("+"), .paren([.number("2"), group([x])], close: .ghost), .operatorSymbol("="), .number("3")]
        XCTAssertThrowsError(try LinearEquationRequest.compile(EditorSnapshot(expression: unclosed, cursor: Cursor())))
    }
    func testScaledGroupsWrappedAroundEquationSides() throws {
        let x = FormulaNode.variable("x")
        func group(_ nodes: [FormulaNode]) -> FormulaNode { .paren(nodes, close: .real) }
        let scaled = group([.number("2"), group([x, .operatorSymbol("+"), .number("1")])])
        let cases: [([FormulaNode], String)] = [
            ([scaled, .operatorSymbol("="), .number("6")], "2"),
            ([group([.number("6")]), .operatorSymbol("="), group([scaled])], "2")
        ]
        for (nodes, expected) in cases {
            let request = try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertEqual(request.root, expected)
            XCTAssertEqual(try request.verifiedResult(roots: [expected]), "x = \(expected)")
        }
        for (constant, expected) in [("2", "无穷多解"), ("3", "无解")] {
            let nodes: [FormulaNode] = [scaled, .operatorSymbol("="), group([.number("2"), x, .operatorSymbol("+"), .number(constant)])]
            XCTAssertEqual(try DegenerateLinearEquation.classify(EditorSnapshot(expression: nodes, cursor: Cursor())).result, expected)
        }
        let open: [FormulaNode] = [.paren([.number("2"), group([x])], close: .ghost), .operatorSymbol("="), .number("2")]
        XCTAssertThrowsError(try LinearEquationRequest.compile(EditorSnapshot(expression: open, cursor: Cursor())))
    }
    func testScaledParenthesesLinearizationAndDomain() throws {
        let x = FormulaNode.variable("x")
        func group(_ nodes: [FormulaNode]) -> FormulaNode { .paren(nodes, close: .real) }
        let cases: [([FormulaNode], String)] = [
            ([.number("2"), group([x, .operatorSymbol("+"), .number("1")]), .operatorSymbol("="), .number("6")], "2"),
            ([.operatorSymbol("-"), .number("3"), .operatorSymbol("*"), group([x, .operatorSymbol("-"), .number("2")]), .operatorSymbol("="), .number("0")], "2"),
            ([.number("0.5"), group([x, .operatorSymbol("+"), .number("1")]), .operatorSymbol("="), .number("2")], "3")
        ]
        for (nodes, expected) in cases {
            let request = try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertEqual(request.root, expected)
            XCTAssertEqual(try request.verifiedResult(roots: [expected]), "x = \(expected)")
            XCTAssertTrue(request.steps[0].contains("展开"))
        }
        let same: [FormulaNode] = [.number("2"), group([x, .operatorSymbol("+"), .number("1")]), .operatorSymbol("="), .number("2"), x, .operatorSymbol("+"), .number("2")]
        XCTAssertEqual(try DegenerateLinearEquation.classify(EditorSnapshot(expression: same, cursor: Cursor())).result, "无穷多解")
        let inconsistent: [FormulaNode] = [.number("2"), group([x, .operatorSymbol("+"), .number("1")]), .operatorSymbol("="), .number("2"), x, .operatorSymbol("+"), .number("3")]
        XCTAssertEqual(try DegenerateLinearEquation.classify(EditorSnapshot(expression: inconsistent, cursor: Cursor())).result, "无解")
        let nonLinear: [FormulaNode] = [.number("2"), group([.power([x], [.number("2")])]), .operatorSymbol("="), .number("2")]
        XCTAssertThrowsError(try LinearEquationRequest.compile(EditorSnapshot(expression: nonLinear, cursor: Cursor())))
        let tooLarge: [FormulaNode] = [.number("10000"), group([x]), .operatorSymbol("="), .number("2")]
        XCTAssertThrowsError(try LinearEquationRequest.compile(EditorSnapshot(expression: tooLarge, cursor: Cursor())))
    }
    func testClosedParenthesesAroundWholeSides() throws {
        func group(_ nodes: [FormulaNode]) -> FormulaNode { .paren(nodes, close: .real) }
        let x = FormulaNode.variable("x")
        let cases: [([FormulaNode], String)] = [
            ([group([.number("2"), x, .operatorSymbol("+"), .number("1")]), .operatorSymbol("="), .number("5")], "2"),
            ([group([.number("0.5"), x]), .operatorSymbol("="), group([.number("100")])], "200"),
            ([group([group([.number("3")])]), .operatorSymbol("="), group([.number("2"), x, .operatorSymbol("+"), .number("1")])], "1")
        ]
        for (nodes, expected) in cases {
            let request = try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertEqual(request.root, expected)
            XCTAssertEqual(try request.verifiedResult(roots: [expected]), "x = \(expected)")
        }
        let identity: [FormulaNode] = [group([x, .operatorSymbol("+"), .number("1")]), .operatorSymbol("="), group([x, .operatorSymbol("+"), .number("1")])]
        XCTAssertEqual(try DegenerateLinearEquation.classify(EditorSnapshot(expression: identity, cursor: Cursor())).result, "无穷多解")
        var tooDeep: FormulaNode = x
        for _ in 0..<33 { tooDeep = group([tooDeep]) }
        XCTAssertThrowsError(try LinearEquationRequest.compile(EditorSnapshot(expression: [tooDeep, .operatorSymbol("="), .number("1")], cursor: Cursor())))
        let unclosed: [FormulaNode] = [.paren([.number("2"), x], close: .ghost), .operatorSymbol("="), .number("1")]
        XCTAssertThrowsError(try LinearEquationRequest.compile(EditorSnapshot(expression: unclosed, cursor: Cursor())))
        let multiplied: [FormulaNode] = [.number("2"), group([x, .operatorSymbol("+"), .number("1")]), .operatorSymbol("="), .number("4")]
        XCTAssertEqual(try LinearEquationRequest.compile(EditorSnapshot(expression: multiplied, cursor: Cursor())).root, "1")
    }
    func testFourDigitDecimalIntegerPartsAndMixedConstants() throws {
        let cases: [([FormulaNode], String)] = [
            ([.number("0.5"), .variable("x"), .operatorSymbol("="), .number("100")], "200"),
            ([.number("100.00"), .variable("x"), .operatorSymbol("="), .number("1")], "1/100"),
            ([.number("9999.99"), .variable("x"), .operatorSymbol("="), .number("1")], "100/999999"),
            ([.number("1000.50"), .operatorSymbol("="), .number("500.25"), .variable("x")], "2")
        ]
        for (nodes, expected) in cases {
            let request = try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertEqual(request.root, expected)
            XCTAssertTrue(request.steps[0].contains("乘以"))
            XCTAssertEqual(try request.verifiedResult(roots: [expected]), "x = \(expected)")
        }
        for (right, expected) in [("9999.99", "无穷多解"), ("9999.98", "无解")] {
            let nodes: [FormulaNode] = [.number("1000.50"), .variable("x"), .operatorSymbol("+"), .number("9999.99"), .operatorSymbol("="), .number("1000.50"), .variable("x"), .operatorSymbol("+"), .number(right)]
            XCTAssertEqual(try DegenerateLinearEquation.classify(EditorSnapshot(expression: nodes, cursor: Cursor())).result, expected)
        }
    }
    func testFourDigitIntegerEquationsAndDegenerateCases() throws {
        let cases: [([FormulaNode], String)] = [
            ([.number("1200"), .variable("x"), .operatorSymbol("+"), .number("3400"), .operatorSymbol("="), .number("1000")], "-2"),
            ([.number("9999"), .variable("x"), .operatorSymbol("="), .number("1")], "1/9999"),
            ([.number("9999"), .operatorSymbol("="), .number("1000"), .variable("x"), .operatorSymbol("+"), .number("999")], "9"),
            ([.number("9999"), .variable("x"), .operatorSymbol("+"), .number("9999"), .operatorSymbol("="), .operatorSymbol("-"), .number("9999"), .variable("x"), .operatorSymbol("-"), .number("9999")], "-1")
        ]
        for (nodes, expected) in cases {
            let request = try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertEqual(request.root, expected)
            XCTAssertEqual(try request.verifiedResult(roots: [expected]), "x = \(expected)")
        }
        for (right, expected) in [("9999", "无穷多解"), ("9998", "无解")] {
            let nodes: [FormulaNode] = [.number("9999"), .variable("x"), .operatorSymbol("+"), .number("9999"), .operatorSymbol("="), .number("9999"), .variable("x"), .operatorSymbol("+"), .number(right)]
            XCTAssertEqual(try DegenerateLinearEquation.classify(EditorSnapshot(expression: nodes, cursor: Cursor())).result, expected)
        }
    }
    func testZeroCoefficientClassifiesAllBoundedConstants() throws {
        for b in 0...9 {
            for c in -9...9 {
                for operation in ["+", "-"] {
                    for explicit in [false, true] {
                        for negativeZero in [false, true] {
                            let prefix: [FormulaNode] = negativeZero ? [.operatorSymbol("-"), .number("0")] : [.number("0")]
                            let multiply: [FormulaNode] = explicit ? [.operatorSymbol("*")] : []
                            let right: [FormulaNode] = c < 0 ? [.operatorSymbol("-"), .number(String(-c))] : [.number(String(c))]
                            let nodes = prefix + multiply + [.variable("x"), .operatorSymbol(operation), .number(String(b)), .operatorSymbol("=")] + right
                            let result = try DegenerateLinearEquation.classify(EditorSnapshot(expression: nodes, cursor: Cursor()))
                            let left = operation == "-" ? -b : b
                            XCTAssertEqual(result.result, left == c ? "无穷多解" : "无解")
                            XCTAssertEqual(result.steps.count, 3)
                        }
                    }
                }
            }
        }
        let zero = EditorSnapshot(expression: [.number("0"), .variable("x"), .operatorSymbol("="), .number("0")], cursor: Cursor())
        XCTAssertEqual(try DegenerateLinearEquation.classify(zero).result, "无穷多解")
        let nonzero = EditorSnapshot(expression: [.number("1"), .variable("x"), .operatorSymbol("="), .number("0")], cursor: Cursor())
        XCTAssertThrowsError(try DegenerateLinearEquation.classify(nonzero))
    }
    func testImplicitCoefficientAndNoConstant() throws {
        for (nodes, expected) in [
            ([FormulaNode.variable("x"), .operatorSymbol("="), .number("3")], "3"),
            ([FormulaNode.operatorSymbol("-"), .variable("x"), .operatorSymbol("="), .number("3")], "-3"),
            ([FormulaNode.number("2"), .variable("x"), .operatorSymbol("="), .number("3")], "3/2"),
            ([FormulaNode.variable("x"), .operatorSymbol("+"), .number("2"), .operatorSymbol("="), .number("3")], "1")
        ] {
            let request = try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))
            XCTAssertEqual(request.root, expected)
            XCTAssertEqual(try request.verifiedResult(roots: [expected]), "x = \(expected)")
        }
    }
    func testExactSolutionAndVerification() throws {
        let snapshot = EditorSnapshot(expression: [.number("2"), .variable("x"), .operatorSymbol("+"), .number("3"), .operatorSymbol("="), .number("4")], cursor: Cursor())
        let request = try LinearEquationRequest.compile(snapshot)
        XCTAssertEqual(request.root, "1/2")
        XCTAssertEqual(try request.verifiedResult(roots: ["1/2"]), "x = 1/2")
        XCTAssertEqual(request.steps.count, 3)
        XCTAssertThrowsError(try request.verifiedResult(roots: ["2"]))
        XCTAssertThrowsError(try request.verifiedResult(roots: ["1/2", "2"]))
    }

    func testUnsupportedAndZeroCoefficient() {
        for nodes: [FormulaNode] in [
            [.number("0"), .variable("x"), .operatorSymbol("+"), .number("1"), .operatorSymbol("="), .number("1")],
            [.number("2"), .variable("x"), .operatorSymbol("+"), .variable("x"), .operatorSymbol("="), .number("1")],
            [.number("2"), .variable("x"), .operatorSymbol("+"), .number("1"), .operatorSymbol("="), .variable("y")],
            [.number("2"), .variable("x"), .operatorSymbol("+"), .number("1"), .operatorSymbol("=")]
        ] { XCTAssertThrowsError(try LinearEquationRequest.compile(EditorSnapshot(expression: nodes, cursor: Cursor()))) }
    }
}
