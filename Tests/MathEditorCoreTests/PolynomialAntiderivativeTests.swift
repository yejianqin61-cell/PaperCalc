import XCTest
@testable import MathEditorCore

final class PolynomialAntiderivativeTests: XCTestCase {
    func testQuadraticSquareRootAntiderivatives() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        for a in 1...9 {
            let value = a * a
            let cases: [([FormulaNode], String)] = [
                ([square, .operatorSymbol("+"), .number(String(value))], "(1/2)×(x×sqrt(x^2 + \(value)) + \(value)×ln(x + sqrt(x^2 + \(value)))) + C"),
                ([.number(String(value)), .operatorSymbol("+"), square], "(1/2)×(x×sqrt(x^2 + \(value)) + \(value)×ln(x + sqrt(x^2 + \(value)))) + C"),
                ([.number(String(value)), .operatorSymbol("-"), square], "(1/2)×(x×sqrt(\(value) - x^2) + \(value)×asin(\(a == 1 ? "x" : "x/\(a)"))) + C")
            ]
            for (body, expected) in cases {
                for index: [FormulaNode]? in [nil, [.number("2")]] {
                    for degrees in [false, true] {
                        let node = FormulaNode.radical(index: index, radicand: body)
                        XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [node], cursor: Cursor()), degrees: degrees), expected)
                    }
                }
            }
        }
        let invalid = FormulaNode.radical(index: nil, radicand: [.number("2"), .operatorSymbol("+"), square])
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [invalid], cursor: Cursor())))
    }
    func testLogDerivativeOfFactorableQuadratic() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        for a in 1...5 {
            for b in a...5 {
                let numerator: [FormulaNode] = [.number("2"), x, .operatorSymbol("+"), .number(String(a + b))]
                let denominator: [FormulaNode] = [square, .operatorSymbol("+"), .number(String(a + b)), x, .operatorSymbol("+"), .number(String(a * b))]
                for expression: [FormulaNode] in [[.fraction(numerator, denominator)], [.paren(numerator, close: .real), .operatorSymbol("/"), .paren(denominator, close: .ghost)]] {
                    for degrees in [false, true] {
                        XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor()), degrees: degrees), "ln(|x + \(a)|) + ln(|x + \(b)|) + C")
                    }
                }
            }
        }
        let invalid: [FormulaNode] = [.fraction([.number("2"), x, .operatorSymbol("+"), .number("3")], [square, .operatorSymbol("+"), .number("3"), x, .operatorSymbol("+"), .number("3")])]
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: invalid, cursor: Cursor())))
    }
    func testReciprocalXTimesShiftedX() throws {
        let x = FormulaNode.variable("x")
        for a in 1...9 {
            let body: [FormulaNode] = [x, .operatorSymbol("*"), .paren([x, .operatorSymbol("+"), .number(String(a))], close: .ghost)]
            for expression: [FormulaNode] in [[.fraction([.number("1")], body)], [.number("1"), .operatorSymbol("/"), .paren(body, close: .real)]] {
                for degrees in [false, true] {
                    XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor()), degrees: degrees), "(1/\(a))×(ln(|x|) - ln(|x + \(a)|)) + C")
                }
            }
        }
        let body: [FormulaNode] = [x, .operatorSymbol("*"), .paren([x, .operatorSymbol("+"), .number("10")], close: .real)]
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [.fraction([.number("1")], body)], cursor: Cursor())))
    }
    func testReciprocalShiftedPositiveQuadratic() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        for a in 1...9 {
            for b in [1, 5, 9] {
                let body: [FormulaNode] = [square, .operatorSymbol("+"), .number(String(2 * a)), x, .operatorSymbol("+"), .number(String(a * a + b * b))]
                for expression: [FormulaNode] in [[.fraction([.number("1")], body)], [.number("1"), .operatorSymbol("/"), .paren(body, close: .ghost)]] {
                    for degrees in [false, true] {
                        XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor()), degrees: degrees), "(1/\(b))×atan((x + \(a))/\(b)) + C")
                    }
                }
            }
        }
        let body: [FormulaNode] = [square, .operatorSymbol("+"), .number("4"), x, .operatorSymbol("+"), .number("6")]
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [.fraction([.number("1")], body)], cursor: Cursor())))
    }
    func testReciprocalPerfectSquarePolynomial() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        for a in 1...9 {
            let expanded: [FormulaNode] = [square, .operatorSymbol("+"), .number(String(2 * a)), .operatorSymbol("*"), x, .operatorSymbol("+"), .number(String(a * a))]
            let factored: [FormulaNode] = [.power([x, .operatorSymbol("+"), .number(String(a))], [.number("2")])]
            for denominator in [expanded, factored] {
                for expression: [FormulaNode] in [[.fraction([.number("1")], denominator)], [.number("1"), .operatorSymbol("/"), .paren(denominator, close: .ghost)]] {
                    for degrees in [false, true] {
                        XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor()), degrees: degrees), "-1/(x + \(a)) + C")
                    }
                }
            }
        }
        let invalid: [FormulaNode] = [square, .operatorSymbol("+"), .number("2"), x, .operatorSymbol("+"), .number("3")]
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [.fraction([.number("1")], invalid)], cursor: Cursor())))
    }
    func testLinearOffsetOverPositiveQuadratic() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        for a in 1...9 {
            for c in [1, 5, 9] {
                for numerator: [FormulaNode] in [[x, .operatorSymbol("+"), .number(String(c))], [.number(String(c)), .operatorSymbol("+"), x]] {
                    let denominator: [FormulaNode] = [square, .operatorSymbol("+"), .number(String(a * a))]
                    let forms: [[FormulaNode]] = [[.fraction(numerator, denominator)], [.paren(numerator, close: .real), .operatorSymbol("/"), .paren(denominator, close: .ghost)]]
                    for expression in forms {
                        for degrees in [false, true] {
                            let angle = a == 1 ? "x" : "x/\(a)"
                            let expected = "(1/2)×ln(x^2 + \(a * a)) + (\(c)/\(a))×atan(\(angle)) + C"
                            XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor()), degrees: degrees), expected)
                        }
                    }
                }
            }
        }
        let invalid: [FormulaNode] = [.fraction([x, .operatorSymbol("+"), .number("10")], [square, .operatorSymbol("+"), .number("1")])]
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: invalid, cursor: Cursor())))
    }
    func testReciprocalXTimesNaturalLog() throws {
        let x = FormulaNode.variable("x")
        let functions: [FormulaNode] = [.log(base: nil, argument: [x]), .function("ln", [x], close: .ghost)]
        for fn in functions {
            for denominator: [FormulaNode] in [[x, fn], [x, .operatorSymbol("*"), fn]] {
                for expression: [FormulaNode] in [[.fraction([.number("1")], denominator)], [.number("1"), .operatorSymbol("/"), .paren(denominator, close: .ghost)]] {
                    for degrees in [false, true] {
                        XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor()), degrees: degrees), "ln(|ln(x)|) + C")
                    }
                }
            }
        }
        let shifted = FormulaNode.log(base: nil, argument: [.number("2"), x])
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [.fraction([.number("1")], [x, shifted])], cursor: Cursor())))
    }
    func testCubedTrigonometricAntiderivatives() throws {
        let x = FormulaNode.variable("x")
        for a in 1...5 {
            for name in ["sin", "cos"] {
                let fn = FormulaNode.function(name, [.number(String(a)), x], close: .ghost)
                let node = FormulaNode.power([fn], [.number("3")])
                for degrees in [false, true] {
                    let factor = degrees ? "180/(\(a)×π)" : "1/\(a)"
                    let phase = degrees ? "(\(a)×x)°" : "\(a)×x"
                    let expected = name == "sin" ? "(\(factor))×(-cos(\(phase)) + (1/3)×cos(\(phase))^3) + C" : "(\(factor))×(sin(\(phase)) - (1/3)×sin(\(phase))^3) + C"
                    XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [node], cursor: Cursor()), degrees: degrees), expected)
                }
            }
        }
        let fn = FormulaNode.function("sin", [.number("6"), x], close: .real)
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [.power([fn], [.number("3")])], cursor: Cursor())))
    }
    func testExponentialTimesTrigonometricAntiderivatives() throws {
        let x = FormulaNode.variable("x")
        let exponential = FormulaNode.power([.variable("e")], [x])
        let sine = FormulaNode.function("sin", [x], close: .ghost)
        let cosine = FormulaNode.function("cos", [.number("2"), x], close: .ghost)
        for expression: [FormulaNode] in [[exponential, sine], [exponential, .operatorSymbol("*"), sine]] {
            let snapshot = EditorSnapshot(expression: expression, cursor: Cursor())
            XCTAssertEqual(try PolynomialAntiderivative.integrate(snapshot), "e^(1×x)×(1×sin(1×x) - 1×cos(1×x))/(2) + C")
            XCTAssertEqual(try PolynomialAntiderivative.integrate(snapshot, degrees: true), "e^(1×x)×(1×sin((1×x)°) - (1×π/180)×cos((1×x)°))/((1 + ((1×π/180))^2)) + C")
        }
        let snapshot = EditorSnapshot(expression: [exponential, cosine], cursor: Cursor())
        XCTAssertEqual(try PolynomialAntiderivative.integrate(snapshot), "e^(1×x)×(1×cos(2×x) + 2×sin(2×x))/(5) + C")
        let shifted = FormulaNode.power([.variable("e")], [x, .operatorSymbol("+"), .number("1")])
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [shifted, sine], cursor: Cursor())))
    }
    func testSameTrigonometricProductsAntiderivatives() throws {
        let x = FormulaNode.variable("x")
        func fn(_ name: String, _ a: Int) -> FormulaNode { .function(name, [.number(String(a)), x], close: .ghost) }
        let cases: [([FormulaNode], String, String)] = [
            ([fn("sin", 1), fn("sin", 1)], "(1/2)×x - (1/4)×sin(2×x) + C", "(1/2)×x - (180/(4×π))×sin((2×x)°) + C"),
            ([fn("cos", 2), .operatorSymbol("*"), fn("cos", 2)], "(1/2)×x + (1/8)×sin(4×x) + C", "(1/2)×x + (180/(8×π))×sin((4×x)°) + C"),
            ([fn("sin", 3), fn("sin", 2)], "(1/2)×sin(1×x) - (1/10)×sin(5×x) + C", "(180/(2×π))×sin((1×x)°) - (180/(10×π))×sin((5×x)°) + C")
        ]
        for (expression, radians, degrees) in cases {
            let snapshot = EditorSnapshot(expression: expression, cursor: Cursor())
            XCTAssertEqual(try PolynomialAntiderivative.integrate(snapshot), radians)
            XCTAssertEqual(try PolynomialAntiderivative.integrate(snapshot, degrees: true), degrees)
            let reverse = expression.count == 2 ? [expression[1], expression[0]] : [expression[2], .operatorSymbol("*"), expression[0]]
            let reversedSnapshot = EditorSnapshot(expression: reverse, cursor: Cursor())
            XCTAssertEqual(try PolynomialAntiderivative.integrate(reversedSnapshot), radians)
            XCTAssertEqual(try PolynomialAntiderivative.integrate(reversedSnapshot, degrees: true), degrees)
        }
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [fn("cos", 1), fn("cos", 6)], cursor: Cursor())))
    }
    func testSineTimesCosineAntiderivatives() throws {
        let x = FormulaNode.variable("x")
        func fn(_ name: String, _ a: Int) -> FormulaNode { .function(name, [.number(String(a)), x], close: .ghost) }
        let cases: [([FormulaNode], String, String)] = [
            ([fn("sin", 1), fn("cos", 1)], "-(1/4)×cos(2×x) + C", "-(180/(4×π))×cos((2×x)°) + C"),
            ([fn("sin", 2), .operatorSymbol("*"), fn("cos", 3)], "-(1/10)×cos(5×x) + (1/2)×cos(1×x) + C", "-(180/(10×π))×cos((5×x)°) + (180/(2×π))×cos((1×x)°) + C"),
            ([fn("sin", 3), fn("cos", 2)], "-(1/10)×cos(5×x) - (1/2)×cos(1×x) + C", "-(180/(10×π))×cos((5×x)°) - (180/(2×π))×cos((1×x)°) + C")
        ]
        for (expression, radians, degrees) in cases {
            let snapshot = EditorSnapshot(expression: expression, cursor: Cursor())
            XCTAssertEqual(try PolynomialAntiderivative.integrate(snapshot), radians)
            XCTAssertEqual(try PolynomialAntiderivative.integrate(snapshot, degrees: true), degrees)
            let reverse = expression.count == 2 ? [expression[1], expression[0]] : [expression[2], .operatorSymbol("*"), expression[0]]
            let reversedSnapshot = EditorSnapshot(expression: reverse, cursor: Cursor())
            XCTAssertEqual(try PolynomialAntiderivative.integrate(reversedSnapshot), radians)
            XCTAssertEqual(try PolynomialAntiderivative.integrate(reversedSnapshot, degrees: true), degrees)
        }
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [fn("sin", 6), fn("cos", 1)], cursor: Cursor())))
    }
    func testDifferenceOfSquaresReciprocal() throws {
        let square = FormulaNode.power([.variable("x")], [.number("2")])
        for a in 1...9 {
            let body: [FormulaNode] = [square, .operatorSymbol("-"), .number(String(a * a))]
            for expression: [FormulaNode] in [[.fraction([.number("1")], body)], [.number("1"), .operatorSymbol("/"), .paren(body, close: .ghost)]] {
                for degrees in [false, true] {
                    XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor()), degrees: degrees), "(1/\(2 * a))×(ln(|x - \(a)|) - ln(|x + \(a)|)) + C")
                }
            }
        }
        let body: [FormulaNode] = [square, .operatorSymbol("-"), .number("2")]
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [.fraction([.number("1")], body)], cursor: Cursor())))
    }
    func testSquaredPositiveQuadraticReciprocal() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        for a in 1...9 {
            let c = a * a
            for body: [FormulaNode] in [[square, .operatorSymbol("+"), .number(String(c))], [.number(String(c)), .operatorSymbol("+"), square]] {
                for base: [FormulaNode] in [body, [.paren(body, close: .real)]] {
                    let denominator = FormulaNode.power(base, [.number("2")])
                    for expression: [FormulaNode] in [[.fraction([.number("1")], [denominator])], [.number("1"), .operatorSymbol("/"), denominator]] {
                        for degrees in [false, true] {
                            let angle = a == 1 ? "x" : "x/\(a)"
                            let expected = "x/(\(2 * c)×(x^2 + \(c))) + (1/\(2 * a * c))×atan(\(angle)) + C"
                            XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor()), degrees: degrees), expected)
                        }
                    }
                }
            }
        }
        let nonSquare = FormulaNode.power([square, .operatorSymbol("+"), .number("2")], [.number("2")])
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [.fraction([.number("1")], [nonSquare])], cursor: Cursor())))
    }
    func testPowerTimesTrigonometricAntiderivatives() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let cube = FormulaNode.power([x], [.number("3")])
        let sin = FormulaNode.function("sin", [x], close: .ghost)
        let cos = FormulaNode.function("cos", [.number("2"), x], close: .ghost)
        let cases: [([FormulaNode], String, String)] = [
            ([square, sin], "-(1/(1))×x^2×cos(1×x) + (2/(1))×x×sin(1×x) + (2/(1))×cos(1×x) + C", "-(180/(1×π))×x^2×cos((1×x)°) + (64800/(1×π^2))×x×sin((1×x)°) + (11664000/(1×π^3))×cos((1×x)°) + C"),
            ([cube, .operatorSymbol("*"), cos], "(1/(2))×x^3×sin(2×x) + (3/(4))×x^2×cos(2×x) - (6/(8))×x×sin(2×x) - (6/(16))×cos(2×x) + C", "(180/(2×π))×x^3×sin((2×x)°) + (97200/(4×π^2))×x^2×cos((2×x)°) - (34992000/(8×π^3))×x×sin((2×x)°) - (6298560000/(16×π^4))×cos((2×x)°) + C")
        ]
        for (expression, radians, degrees) in cases {
            let snapshot = EditorSnapshot(expression: expression, cursor: Cursor())
            XCTAssertEqual(try PolynomialAntiderivative.integrate(snapshot), radians)
            XCTAssertEqual(try PolynomialAntiderivative.integrate(snapshot, degrees: true), degrees)
        }
        let fourth = FormulaNode.power([x], [.number("4")])
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [fourth, sin], cursor: Cursor())))
    }
    func testLinearTimesTrigonometricAntiderivatives() throws {
        let x = FormulaNode.variable("x")
        for a in 1...5 {
            for name in ["sin", "cos"] {
                let fn = FormulaNode.function(name, [.number(String(a)), .operatorSymbol("*"), x], close: .ghost)
                for expression: [FormulaNode] in [[x, fn], [x, .operatorSymbol("*"), fn]] {
                    for degrees in [false, true] {
                        let phase = degrees ? "(\(a)×x)°" : "\(a)×x"
                        let first = degrees ? "180/(\(a)×π)" : "1/\(a)"
                        let second = degrees ? "32400/(\(a * a)×π^2)" : "1/\(a * a)"
                        let expected = name == "sin" ? "-(\(first))×x×cos(\(phase)) + (\(second))×sin(\(phase)) + C" : "(\(first))×x×sin(\(phase)) + (\(second))×cos(\(phase)) + C"
                        XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor()), degrees: degrees), expected)
                    }
                }
            }
        }
        let fn = FormulaNode.function("sin", [.number("6"), x], close: .real)
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [x, fn], cursor: Cursor())))
    }
    func testTangentSquareAndReciprocalCosineSquare() throws {
        let x = FormulaNode.variable("x")
        for a in 1...5 {
            for name in ["tan", "cos"] {
                let argument: [FormulaNode] = [.number(String(a)), .operatorSymbol("*"), x]
                let square = FormulaNode.power([.function(name, argument, close: .ghost)], [.number("2")])
                let expressions: [[FormulaNode]] = name == "tan" ? [[square]] : [[.fraction([.number("1")], [square])], [.number("1"), .operatorSymbol("/"), square]]
                for expression in expressions {
                    for degrees in [false, true] {
                        let factor = degrees ? "180/(\(a)×π)" : "1/\(a)"
                        let phase = degrees ? "(\(a)×x)°" : "\(a)×x"
                        let expected = "(\(factor))×tan(\(phase))" + (name == "tan" ? " - x + C" : " + C")
                        XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor()), degrees: degrees), expected)
                    }
                }
            }
        }
        let square = FormulaNode.power([.function("tan", [.number("6"), x], close: .real)], [.number("2")])
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [square], cursor: Cursor())))
    }
    func testReciprocalSquareRootDifferenceAntiderivative() throws {
        let square = FormulaNode.power([.variable("x")], [.number("2")])
        for a in 1...9 {
            for index: [FormulaNode]? in [nil, [.number("2")]] {
                let root = FormulaNode.radical(index: index, radicand: [.number(String(a * a)), .operatorSymbol("-"), square])
                for expression: [FormulaNode] in [[.fraction([.number("1")], [root])], [.number("1"), .operatorSymbol("/"), root]] {
                    for degrees in [false, true] {
                        let expected = a == 1 ? "asin(x) + C" : "asin(x/\(a)) + C"
                        XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor()), degrees: degrees), expected)
                    }
                }
            }
        }
        for constant in [0, 2, 100] {
            let root = FormulaNode.radical(index: nil, radicand: [.number(String(constant)), .operatorSymbol("-"), square])
            XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [.fraction([.number("1")], [root])], cursor: Cursor())))
        }
    }
    func testShiftedSquareRootAntiderivative() throws {
        let x = FormulaNode.variable("x")
        for constant in 1...9 {
            for body: [FormulaNode] in [[x, .operatorSymbol("+"), .number(String(constant))], [.number(String(constant)), .operatorSymbol("+"), x]] {
                for index: [FormulaNode]? in [nil, [.number("2")]] {
                    let root = FormulaNode.radical(index: index, radicand: body)
                    for degrees in [false, true] {
                        XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [root], cursor: Cursor()), degrees: degrees), "(2/3)×(x + \(constant))×sqrt(x + \(constant)) + C")
                    }
                }
            }
        }
        for constant in [0, 10] {
            let root = FormulaNode.radical(index: nil, radicand: [x, .operatorSymbol("+"), .number(String(constant))])
            XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [root], cursor: Cursor())))
        }
    }
    func testHyperbolicTangentAntiderivative() throws {
        let x = FormulaNode.variable("x")
        for coefficient in 1...5 {
            var arguments: [[FormulaNode]] = [[.number(String(coefficient)), x], [.number(String(coefficient)), .operatorSymbol("*"), x]]
            if coefficient == 1 { arguments.append([x]) }
            for argument in arguments {
                let expression = [FormulaNode.function("tanh", argument, close: .real)]
                for degrees in [false, true] {
                    XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor()), degrees: degrees), "(1/\(coefficient))×ln(cosh(\(coefficient)×x)) + C")
                }
            }
        }
        for argument: [FormulaNode] in [[.number("6"), x], [x, .operatorSymbol("+"), .number("1")]] {
            let expression = [FormulaNode.function("tanh", argument, close: .real)]
            XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor())))
        }
    }
    func testQuadraticRadicalProductsAndQuotients() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        for constant in 1...9 {
            for body: [FormulaNode] in [[.number(String(constant)), .operatorSymbol("+"), square], [square, .operatorSymbol("+"), .number(String(constant))]] {
                let root = FormulaNode.radical(index: nil, radicand: body)
                for degrees in [false, true] {
                    for product: [FormulaNode] in [[x, root], [x, .operatorSymbol("*"), root]] {
                        XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: product, cursor: Cursor()), degrees: degrees), "(1/3)×(x^2 + \(constant))×sqrt(x^2 + \(constant)) + C")
                    }
                    for quotient: [FormulaNode] in [[x, .operatorSymbol("/"), root], [.fraction([x], [root])]] {
                        XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: quotient, cursor: Cursor()), degrees: degrees), "sqrt(x^2 + \(constant)) + C")
                    }
                }
            }
        }
        for constant in [0, 10] {
            let root = FormulaNode.radical(index: nil, radicand: [.number(String(constant)), .operatorSymbol("+"), square])
            for expression: [FormulaNode] in [[x, root], [.fraction([x], [root])]] {
                XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor())))
            }
        }
    }
    func testSquaredTrigonometricAntiderivativeAndModes() throws {
        let x = FormulaNode.variable("x")
        for name in ["sin", "cos"] {
            for coefficient in 1...5 {
                for argument: [FormulaNode] in [[.number(String(coefficient)), x], [.number(String(coefficient)), .operatorSymbol("*"), x]] {
                    let function = FormulaNode.function(name, argument, close: .real)
                    let square = FormulaNode.power([function], [.number("2")])
                    let snapshot = EditorSnapshot(expression: [square], cursor: Cursor())
                    let sign = name == "sin" ? " - " : " + "
                    XCTAssertEqual(try PolynomialAntiderivative.integrate(snapshot), "(1/2)×x\(sign)(1/\(4 * coefficient))×sin(\(2 * coefficient)×x) + C")
                    XCTAssertEqual(try PolynomialAntiderivative.integrate(snapshot, degrees: true), "(1/2)×x\(sign)(45/(\(coefficient)×π))×sin((\(2 * coefficient)×x)°) + C")
                }
            }
        }
        for argument: [FormulaNode] in [[.number("6"), x], [x, .operatorSymbol("+"), .number("1")]] {
            let square = FormulaNode.power([.function("sin", argument, close: .real)], [.number("2")])
            XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [square], cursor: Cursor())))
        }
    }
    func testPolynomialTimesExponentialAntiderivativeAndBoundaries() throws {
        let x = FormulaNode.variable("x")
        let e = FormulaNode.variable("e")
        let square = FormulaNode.power([x], [.number("2")])
        let positive = FormulaNode.power([e], [.number("2"), x])
        let negative = FormulaNode.power([e], [.operatorSymbol("-"), x])
        let expressions: [([FormulaNode], String)] = [
            ([x, .power([e], [x])], "e^(1×x)×((1)×x - (1)) + C"),
            ([square, .operatorSymbol("*"), positive], "e^(2×x)×((1/2)×x^2 - (1/2)×x + (1/4)) + C"),
            ([x, negative], "e^(-1×x)×(-(1)×x - (1)) + C")
        ]
        for (expression, expected) in expressions {
            for degrees in [false, true] {
                XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor()), degrees: degrees), expected)
            }
        }
        let unsupported: [[FormulaNode]] = [
            [.power([x], [.number("4")]), .power([e], [x])],
            [x, .power([e], [.number("6"), x])],
            [x, .power([e], [x, .operatorSymbol("+"), .number("1")])],
            [x, .operatorSymbol("/"), .power([e], [x])]
        ]
        for expression in unsupported {
            XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor())))
        }
    }
    func testPowerTimesNaturalLogarithmAntiderivative() throws {
        let x = FormulaNode.variable("x")
        for degree in 1...9 {
            let power: FormulaNode = degree == 1 ? x : .power([x], [.number(String(degree))])
            for coefficient in [1, 2, 9] {
                let argument: [FormulaNode] = coefficient == 1 ? [x] : [.number(String(coefficient)), x]
                let log = FormulaNode.log(base: nil, argument: argument)
                let logText = coefficient == 1 ? "ln(x)" : "ln(\(coefficient)×x)"
                let integrated = degree + 1
                let expected = "(1/\(integrated))×x^\(integrated)×\(logText) - (1/\(integrated * integrated))×x^\(integrated) + C"
                for expression: [FormulaNode] in [[power, log], [power, .operatorSymbol("*"), log]] {
                    for degrees in [false, true] {
                        XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor()), degrees: degrees), expected)
                    }
                }
            }
        }
        let log = FormulaNode.log(base: nil, argument: [x])
        for expression: [FormulaNode] in [[.power([x], [.number("10")]), log], [x, .operatorSymbol("/"), log], [log, x]] {
            XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor())))
        }
    }
    func testNaturalLogarithmOfPositiveLinearMultiple() throws {
        let x = FormulaNode.variable("x")
        for coefficient in 1...9 {
            let text = String(coefficient)
            let expected = coefficient == 1 ? "x×ln(x) - x + C" : "x×ln(\(coefficient)×x) - x + C"
            for argument: [FormulaNode] in [[.number(text), x], [.number(text), .operatorSymbol("*"), x]] {
                for node: FormulaNode in [.log(base: nil, argument: argument), .function("ln", argument, close: .real)] {
                    for degrees in [false, true] {
                        XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [node], cursor: Cursor()), degrees: degrees), expected)
                    }
                }
            }
        }
        let direct = EditorSnapshot(expression: [.log(base: nil, argument: [x])], cursor: Cursor())
        XCTAssertEqual(try PolynomialAntiderivative.integrate(direct), "x×ln(x) - x + C")
        for argument: [FormulaNode] in [[.number("0"), x], [.number("10"), x], [.operatorSymbol("-"), x], [x, .operatorSymbol("+"), .number("1")]] {
            let snapshot = EditorSnapshot(expression: [.log(base: nil, argument: argument)], cursor: Cursor())
            XCTAssertThrowsError(try PolynomialAntiderivative.integrate(snapshot))
        }
    }
    func testCubicNumeratorOverPositiveQuadraticAntiderivative() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let cube = FormulaNode.power([x], [.number("3")])
        for constant in [1, 2, 4, 81] {
            let factor = constant.isMultiple(of: 2) ? String(constant / 2) : "\(constant)/2"
            let expected = "(1/2)×x^2 - (\(factor))×ln(x^2 + \(constant)) + C"
            for denominator: [FormulaNode] in [[.number(String(constant)), .operatorSymbol("+"), square], [square, .operatorSymbol("+"), .number(String(constant))]] {
                for expression: [FormulaNode] in [[.fraction([cube], denominator)], [cube, .operatorSymbol("/"), .paren(denominator, close: .real)]] {
                    for degrees in [false, true] {
                        XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor()), degrees: degrees), expected)
                    }
                }
            }
        }
        for constant in ["0", "82"] {
            let snapshot = EditorSnapshot(expression: [.fraction([cube], [.number(constant), .operatorSymbol("+"), square])], cursor: Cursor())
            XCTAssertThrowsError(try PolynomialAntiderivative.integrate(snapshot))
        }
        let minus = EditorSnapshot(expression: [.fraction([cube], [.number("1"), .operatorSymbol("-"), square])], cursor: Cursor())
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(minus))
    }
    func testQuadraticNumeratorOverPositiveQuadraticAntiderivative() throws {
        let square = FormulaNode.power([.variable("x")], [.number("2")])
        for root in 1...9 {
            let constant = FormulaNode.number(String(root * root))
            let expected = root == 1 ? "x - atan(x) + C" : "x - \(root)×atan(x/\(root)) + C"
            for denominator: [FormulaNode] in [[constant, .operatorSymbol("+"), square], [square, .operatorSymbol("+"), constant]] {
                let expressions: [[FormulaNode]] = [[.fraction([square], denominator)], [square, .operatorSymbol("/"), .paren(denominator, close: .real)]]
                for expression in expressions {
                    for degrees in [false, true] {
                        XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor()), degrees: degrees), expected)
                    }
                }
            }
        }
        for constant in ["0", "2", "100"] {
            let snapshot = EditorSnapshot(expression: [.fraction([square], [.number(constant), .operatorSymbol("+"), square])], cursor: Cursor())
            XCTAssertThrowsError(try PolynomialAntiderivative.integrate(snapshot))
        }
        let minus = EditorSnapshot(expression: [.fraction([square], [.number("1"), .operatorSymbol("-"), square])], cursor: Cursor())
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(minus))
    }
    func testLinearNumeratorOverPositiveQuadraticAntiderivative() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        for constant in [1, 2, 4, 81] {
            for terms: [FormulaNode] in [[.number(String(constant)), .operatorSymbol("+"), square], [square, .operatorSymbol("+"), .number(String(constant))]] {
                let expressions: [[FormulaNode]] = [[.fraction([x], terms)], [x, .operatorSymbol("/"), .paren(terms, close: .real)]]
                for expression in expressions {
                    for degrees in [false, true] {
                        XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor()), degrees: degrees), "(1/2)×ln(x^2 + \(constant)) + C")
                    }
                }
            }
        }
        for constant in ["0", "82"] {
            let snapshot = EditorSnapshot(expression: [.fraction([x], [.number(constant), .operatorSymbol("+"), square])], cursor: Cursor())
            XCTAssertThrowsError(try PolynomialAntiderivative.integrate(snapshot))
        }
        let minus = EditorSnapshot(expression: [.fraction([x], [.number("1"), .operatorSymbol("-"), square])], cursor: Cursor())
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(minus))
    }
    func testReciprocalPositiveQuadraticAntiderivative() throws {
        let square = FormulaNode.power([.variable("x")], [.number("2")])
        for root in 1...9 {
            let constant = FormulaNode.number(String(root * root))
            let expected = root == 1 ? "atan(x) + C" : "(1/\(root))×atan(x/\(root)) + C"
            for terms: [FormulaNode] in [[constant, .operatorSymbol("+"), square], [square, .operatorSymbol("+"), constant]] {
                let expressions: [[FormulaNode]] = [[.fraction([.number("1")], terms)], [.number("1"), .operatorSymbol("/"), .paren(terms, close: .real)]]
                for expression in expressions {
                    for degrees in [false, true] {
                        XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor()), degrees: degrees), expected)
                    }
                }
            }
        }
        for constant in ["0", "2", "100"] {
            let snapshot = EditorSnapshot(expression: [.fraction([.number("1")], [.number(constant), .operatorSymbol("+"), square])], cursor: Cursor())
            XCTAssertThrowsError(try PolynomialAntiderivative.integrate(snapshot))
        }
        let minus = EditorSnapshot(expression: [.fraction([.number("1")], [.number("1"), .operatorSymbol("-"), square])], cursor: Cursor())
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(minus))
    }
    func testPositiveHalfIntegerPowersAndBoundaries() throws {
        let x = FormulaNode.variable("x")
        for numerator in stride(from: 1, through: 15, by: 2) {
            let exponent = FormulaNode.fraction([.number(String(numerator))], [.number("2")])
            let snapshot = EditorSnapshot(expression: [.power([x], [exponent])], cursor: Cursor())
            let degree = (numerator + 1) / 2
            let term = degree == 1 ? "x" : "x^\(degree)"
            XCTAssertEqual(try PolynomialAntiderivative.integrate(snapshot), "(2/\(numerator + 2))×\(term)×sqrt(x) + C")
        }
        for numerator in ["0", "2", "17"] {
            let exponent = FormulaNode.fraction([.number(numerator)], [.number("2")])
            let snapshot = EditorSnapshot(expression: [.power([x], [exponent])], cursor: Cursor())
            XCTAssertThrowsError(try PolynomialAntiderivative.integrate(snapshot))
        }
        let wrongDenominator = FormulaNode.fraction([.number("1")], [.number("3")])
        XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [.power([x], [wrongDenominator])], cursor: Cursor())))
    }
    func testSquareRootAndReciprocalSquareRootBoundaries() throws {
        let x = FormulaNode.variable("x")
        for index: [FormulaNode]? in [nil, [.number("2")]] {
            let root = FormulaNode.radical(index: index, radicand: [x])
            XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [root], cursor: Cursor())), "(2/3)×x×sqrt(x) + C")
            for expression: [FormulaNode] in [[.number("1"), .operatorSymbol("/"), root], [.fraction([.number("1")], [root])]] {
                XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor())), "2×sqrt(x) + C")
            }
        }
        let cube = FormulaNode.radical(index: [.number("3")], radicand: [x])
        let shifted = FormulaNode.radical(index: nil, radicand: [x, .operatorSymbol("-"), .number("1")])
        for expression: [FormulaNode] in [[cube], [shifted], [.fraction([.number("2")], [.radical(index: nil, radicand: [x])])]] {
            XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor())))
        }
    }
    func testReciprocalPowersUseBoundedPowerRule() throws {
        for power in 1...16 {
            let denominator = FormulaNode.power([.variable("x")], [.number(String(power))])
            let expressions: [[FormulaNode]] = [[.number("1"), .operatorSymbol("/"), denominator], [.fraction([.number("1")], [denominator])]]
            let expected = power == 1 ? "ln(|x|) + C" : power == 2 ? "-1/x + C" : "-(1/\(power - 1))×(1/x^\(power - 1)) + C"
            for expression in expressions {
                XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor())), expected)
            }
        }
        for power in [17] {
            let denominator = FormulaNode.power([.variable("x")], [.number(String(power))])
            XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [.fraction([.number("1")], [denominator])], cursor: Cursor())))
        }
    }
    func testReciprocalAntiderivativeAndSupportedBoundary() throws {
        let x = FormulaNode.variable("x")
        let cases: [[FormulaNode]] = [[.number("1"), .operatorSymbol("/"), x], [.fraction([.number("1")], [x])]]
        for expression in cases {
            for degrees in [false, true] {
                XCTAssertEqual(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor()), degrees: degrees), "ln(|x|) + C")
            }
        }
        for expression: [FormulaNode] in [[.number("2"), .operatorSymbol("/"), x], [.fraction([.number("1")], [x, .operatorSymbol("+"), .number("1")])], [.fraction([.number("1")], [.number("0")])]] {
            XCTAssertThrowsError(try PolynomialAntiderivative.integrate(EditorSnapshot(expression: expression, cursor: Cursor())))
        }
    }
    func testCancelledHighDegreeTermsInArgumentsAndConstants() throws {
        let x = FormulaNode.variable("x")
        let square = FormulaNode.power([x], [.number("2")])
        let linear: [FormulaNode] = [square, .operatorSymbol("-"), square, .operatorSymbol("+"), x]
        let constant: [FormulaNode] = [x, .operatorSymbol("-"), x, .operatorSymbol("+"), .number("2")]
        func integrate(_ nodes: [FormulaNode], degrees: Bool = false) throws -> String {
            try PolynomialAntiderivative.integrate(EditorSnapshot(expression: nodes, cursor: Cursor()), degrees: degrees)
        }
        let sine = FormulaNode.function("sin", linear, close: .real)
        XCTAssertEqual(try integrate([sine]), "-cos(x) + C")
        XCTAssertEqual(try integrate([sine], degrees: true), "-(180/π)×cos((x)°) + C")
        XCTAssertEqual(try integrate([.power([.variable("e")], linear)]), "e^(x) + C")
        XCTAssertEqual(try integrate([.fraction([sine], constant)]), "(1/2)×(-cos(x)) + C")
        XCTAssertThrowsError(try integrate([.fraction([sine], [x, .operatorSymbol("-"), x])]))
        XCTAssertThrowsError(try integrate([.function("sin", [square, .operatorSymbol("+"), x], close: .real)]))
    }
    func testRationalFactorChains() throws {
        let x = FormulaNode.variable("x")
        let sin = FormulaNode.function("sin", [x], close: .ghost)
        func integrate(_ nodes: [FormulaNode]) throws -> String {
            try PolynomialAntiderivative.integrate(EditorSnapshot(expression: nodes, cursor: Cursor()))
        }
        XCTAssertEqual(try integrate([.number("2"), .operatorSymbol("*"), sin, .operatorSymbol("/"), .number("3")]), "(2/3)×(-cos(x)) + C")
        XCTAssertEqual(try integrate([sin, .operatorSymbol("/"), .operatorSymbol("-"), .number("2"), .operatorSymbol("*"), .number("3")]), "(-3/2)×(-cos(x)) + C")
        XCTAssertThrowsError(try integrate([.number("2"), .operatorSymbol("/"), sin, .operatorSymbol("*"), .number("3")]))
        XCTAssertThrowsError(try integrate([.number("0"), .operatorSymbol("*"), sin, .operatorSymbol("/"), .number("0")]))
        XCTAssertThrowsError(try integrate([.number("2"), .operatorSymbol("*"), sin, .operatorSymbol("*"), x]))
        XCTAssertThrowsError(try integrate([sin, .operatorSymbol("*"), .number("2"), .operatorSymbol("/")]))
    }
    func testRationalMultiplesOfAntiderivatives() throws {
        let x = FormulaNode.variable("x")
        let sin = FormulaNode.function("sin", [x], close: .ghost)
        let group = FormulaNode.paren([sin, .operatorSymbol("+"), x], close: .real)
        func integrate(_ nodes: [FormulaNode]) throws -> String {
            try PolynomialAntiderivative.integrate(EditorSnapshot(expression: nodes, cursor: Cursor()))
        }
        XCTAssertEqual(try integrate([.number("2"), sin]), "(2)×(-cos(x)) + C")
        XCTAssertEqual(try integrate([.fraction([.number("1")], [.number("2")]), .operatorSymbol("*"), sin]), "(1/2)×(-cos(x)) + C")
        XCTAssertEqual(try integrate([.operatorSymbol("-"), .number("2"), group]), "-((2)×((-cos(x)) + ((1/2)×x^2))) + C")
        XCTAssertEqual(try integrate([sin, .operatorSymbol("*"), .number("2")]), "(2)×(-cos(x)) + C")
        XCTAssertEqual(try integrate([sin, .operatorSymbol("/"), .number("2")]), "(1/2)×(-cos(x)) + C")
        XCTAssertEqual(try integrate([.fraction([sin, .operatorSymbol("+"), x], [.fraction([.number("2")], [.number("3")])])]), "(3/2)×((-cos(x)) + ((1/2)×x^2)) + C")
        XCTAssertThrowsError(try integrate([x, .function("sin", [x, .operatorSymbol("+"), .number("1")], close: .ghost)]))
        XCTAssertThrowsError(try integrate([sin, .operatorSymbol("/"), .number("0")]))
        XCTAssertThrowsError(try integrate([.fraction([sin], [x])]))
        XCTAssertThrowsError(try integrate([.number("0"), .function("sin", [.power([x], [.number("2")])], close: .ghost)]))
        XCTAssertThrowsError(try integrate([.fraction([.number("1")], [.number("0")]), sin]))
    }
    func testParenthesizedAdditiveAntiderivatives() throws {
        let x = FormulaNode.variable("x")
        let sin = FormulaNode.function("sin", [x], close: .ghost)
        let group = FormulaNode.paren([sin, .operatorSymbol("+"), x], close: .real)
        func integrate(_ nodes: [FormulaNode]) throws -> String {
            try PolynomialAntiderivative.integrate(EditorSnapshot(expression: nodes, cursor: Cursor()))
        }
        XCTAssertEqual(try integrate([group]), "(-cos(x)) + ((1/2)×x^2) + C")
        XCTAssertEqual(try integrate([.operatorSymbol("-"), group]), "-((-cos(x)) + ((1/2)×x^2)) + C")
        XCTAssertEqual(try integrate([x, .operatorSymbol("-"), group]), "((1/2)×x^2) - ((-cos(x)) + ((1/2)×x^2)) + C")
        XCTAssertThrowsError(try integrate([.paren([sin, .operatorSymbol("+"), .fraction([.number("1")], [x])], close: .real)]))
    }
    func testAdditiveAntiderivatives() throws {
        let x = FormulaNode.variable("x")
        let sin = FormulaNode.function("sin", [x], close: .ghost)
        let cos = FormulaNode.function("cos", [x], close: .ghost)
        func integrate(_ nodes: [FormulaNode]) throws -> String {
            try PolynomialAntiderivative.integrate(EditorSnapshot(expression: nodes, cursor: Cursor()))
        }
        XCTAssertEqual(try integrate([sin, .operatorSymbol("+"), x]), "(-cos(x)) + ((1/2)×x^2) + C")
        XCTAssertEqual(try integrate([sin, .operatorSymbol("-"), cos]), "(-cos(x)) - (sin(x)) + C")
        XCTAssertEqual(try integrate([.operatorSymbol("-"), sin, .operatorSymbol("+"), cos]), "(-(-cos(x))) + (sin(x)) + C")
        XCTAssertEqual(try integrate([sin, .operatorSymbol("-"), .operatorSymbol("-"), cos]), "(-cos(x)) - (-(sin(x))) + C")
        XCTAssertThrowsError(try integrate([sin, .operatorSymbol("+"), .fraction([.number("1")], [x])]))
        XCTAssertThrowsError(try integrate([sin, .operatorSymbol("+")]))
        XCTAssertThrowsError(try integrate([cos, .operatorSymbol("*"), .function("sin", [x, .operatorSymbol("+"), .number("1")], close: .ghost)]))
    }
    func testLinearHyperbolicAntiderivativesIgnoreAngleMode() throws {
        let x = FormulaNode.variable("x")
        func integrate(_ name: String, _ argument: [FormulaNode], degrees: Bool) throws -> String {
            try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [.function(name, argument, close: .ghost)], cursor: Cursor()), degrees: degrees)
        }
        for degrees in [false, true] {
            XCTAssertEqual(try integrate("sinh", [x], degrees: degrees), "cosh(x) + C")
            XCTAssertEqual(try integrate("cosh", [.number("2"), x, .operatorSymbol("+"), .number("1")], degrees: degrees), "(1/2)×sinh((2)×x + 1) + C")
            XCTAssertEqual(try integrate("sinh", [.operatorSymbol("-"), x], degrees: degrees), "-cosh(-x) + C")
            XCTAssertEqual(try integrate("sinh", [.number("0")], degrees: degrees), "0 + C")
            XCTAssertEqual(try integrate("cosh", [.number("0")], degrees: degrees), "x + C")
            XCTAssertEqual(try integrate("sinh", [.number("30")], degrees: degrees), "(sinh(30))×x + C")
            XCTAssertThrowsError(try integrate("cosh", [.power([x], [.number("2")])], degrees: degrees))
        }
    }
    func testLinearTrigonometricAntiderivativesAndAngleModes() throws {
        let x = FormulaNode.variable("x")
        func integrate(_ name: String, _ argument: [FormulaNode], degrees: Bool = false) throws -> String {
            try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [.function(name, argument, close: .ghost)], cursor: Cursor()), degrees: degrees)
        }
        XCTAssertEqual(try integrate("sin", [x]), "-cos(x) + C")
        XCTAssertEqual(try integrate("cos", [.number("2"), x, .operatorSymbol("+"), .number("1")]), "(1/2)×sin((2)×x + 1) + C")
        XCTAssertEqual(try integrate("sin", [.operatorSymbol("-"), x]), "cos(-x) + C")
        XCTAssertEqual(try integrate("sin", [x], degrees: true), "-(180/π)×cos((x)°) + C")
        XCTAssertEqual(try integrate("cos", [.number("2"), x], degrees: true), "(90/π)×sin(((2)×x)°) + C")
        XCTAssertEqual(try integrate("sin", [.number("0")]), "0 + C")
        XCTAssertEqual(try integrate("cos", [.number("0")]), "x + C")
        XCTAssertEqual(try integrate("sin", [.number("30")], degrees: true), "(sin((30)°))×x + C")
        XCTAssertThrowsError(try integrate("sin", [.power([x], [.number("2")])]))
    }
    func testLinearExponentialAntiderivatives() throws {
        let x = FormulaNode.variable("x")
        func integrate(_ exponent: [FormulaNode]) throws -> String {
            try PolynomialAntiderivative.integrate(EditorSnapshot(expression: [.power([.variable("e")], exponent)], cursor: Cursor()))
        }
        XCTAssertEqual(try integrate([x]), "e^(x) + C")
        XCTAssertEqual(try integrate([.operatorSymbol("-"), x]), "-e^(-x) + C")
        XCTAssertEqual(try integrate([.number("2"), x, .operatorSymbol("+"), .number("1")]), "(1/2)×e^((2)×x + 1) + C")
        XCTAssertEqual(try integrate([.fraction([x], [.number("2")])]), "(2)×e^((1/2)×x) + C")
        XCTAssertEqual(try integrate([.number("0")]), "x + C")
        XCTAssertEqual(try integrate([.operatorSymbol("-"), .number("1")]), "(e^(-1))×x + C")
        XCTAssertThrowsError(try integrate([.power([x], [.number("2")])]))
    }
    func testExactPolynomialAntiderivatives() throws {
        let x = FormulaNode.variable("x")
        func integrate(_ nodes: [FormulaNode]) throws -> String {
            try PolynomialAntiderivative.integrate(EditorSnapshot(expression: nodes, cursor: Cursor()))
        }
        XCTAssertEqual(try integrate([.number("0")]), "0 + C")
        XCTAssertEqual(try integrate([.number("1")]), "x + C")
        XCTAssertEqual(try integrate([.power([x], [.number("2")])]), "(1/3)×x^3 + C")
        XCTAssertEqual(try integrate([.number("3"), .power([x], [.number("2")]), .operatorSymbol("-"), .number("2"), x, .operatorSymbol("+"), .number("1")]), "x - x^2 + x^3 + C")
        XCTAssertEqual(try integrate([.power([x], [.number("16")])]), "(1/17)×x^17 + C")
        XCTAssertEqual(try integrate([.fraction([.number("1")], [x])]), "ln(|x|) + C")
        XCTAssertThrowsError(try integrate([.fraction([x], [.number("0")])]))
    }
}
