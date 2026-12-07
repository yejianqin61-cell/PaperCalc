/// Exact antiderivatives of bounded polynomials and selected linear functions.
public enum PolynomialAntiderivative {
    private static func operand(_ text: String) -> FormulaNode {
        let negative = text.hasPrefix("-")
        let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
        let number: FormulaNode = parts.count == 1 ? .number(String(parts[0])) :
            .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), number] : [number], close: .real)
    }

    private static func linearText(scale: String, offset: String) -> String {
        let negative = scale.hasPrefix("-")
        let magnitude = negative ? String(scale.dropFirst()) : scale
        let variable = magnitude == "1" ? "x" : "(\(magnitude))×x"
        let prefix = (negative ? "-" : "") + variable
        guard offset != "0" else { return prefix }
        return prefix + (offset.hasPrefix("-") ? " - " + String(offset.dropFirst()) : " + " + offset)
    }

    public static func integrate(_ snapshot: EditorSnapshot, degrees: Bool = false) throws -> String {
        try integrate(snapshot, degrees: degrees, allowRestrictedDomain: true)
    }

    private static func integrate(_ snapshot: EditorSnapshot, degrees: Bool, allowRestrictedDomain: Bool) throws -> String {
        try CalculusInputLimits.check(snapshot)
        let reciprocal: [FormulaNode] = [.number("1"), .operatorSymbol("/"), .variable("x")]
        let fraction = FormulaNode.fraction([.number("1")], [.variable("x")])
        if allowRestrictedDomain && (snapshot.expression == reciprocal || snapshot.expression == [fraction]) {
            return "ln(|x|) + C"
        }
        if allowRestrictedDomain {
            if snapshot.expression.count == 1,
               case let .radical(index, body) = snapshot.expression[0],
               (index == nil || index == [.number("2")]), body.count == 3 {
                let square = FormulaNode.power([.variable("x")], [.number("2")])
                let constant: FormulaNode?
                let positive: Bool
                if body[1] == .operatorSymbol("+") {
                    constant = body[0] == square ? body[2] : body[2] == square ? body[0] : nil
                    positive = true
                } else if body[1] == .operatorSymbol("-"), body[2] == square {
                    constant = body[0]; positive = false
                } else { constant = nil; positive = false }
                if case let .number(text) = constant, let value = Int(text), text == String(value),
                   let a = (1...9).first(where: { $0 * $0 == value }) {
                    if positive { return "(1/2)×(x×sqrt(x^2 + \(value)) + \(value)×ln(x + sqrt(x^2 + \(value)))) + C" }
                    let angle = a == 1 ? "x" : "x/\(a)"
                    return "(1/2)×(x×sqrt(\(value) - x^2) + \(value)×asin(\(angle))) + C"
                }
            }
            let derivativeFraction: (top: [FormulaNode], bottom: [FormulaNode])?
            if snapshot.expression.count == 1, case let .fraction(top, bottom) = snapshot.expression[0] { derivativeFraction = (top, bottom) }
            else if snapshot.expression.count == 3, snapshot.expression[1] == .operatorSymbol("/"),
                    case let .paren(top, _) = snapshot.expression[0], case let .paren(bottom, _) = snapshot.expression[2] { derivativeFraction = (top, bottom) }
            else { derivativeFraction = nil }
            if let fraction = derivativeFraction {
                let coefficients: (top: [String], bottom: [String])?
                do {
                    coefficients = (try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: fraction.top, cursor: Cursor())),
                                    try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: fraction.bottom, cursor: Cursor())))
                } catch is CancellationError { throw CancellationError() }
                catch { coefficients = nil }
                if let coefficients {
                    for a in 1...5 {
                        for b in a...5 {
                            let top = [String(a + b), "2"]
                            let bottom = [String(a * b), String(a + b), "1"]
                            if coefficients.top == top && coefficients.bottom == bottom {
                                return "ln(|x + \(a)|) + ln(|x + \(b)|) + C"
                            }
                        }
                    }
                }
            }
            let squareDenominator: [FormulaNode]?
            if snapshot.expression.count == 1, case let .fraction(top, bottom) = snapshot.expression[0], top == [.number("1")] { squareDenominator = bottom }
            else if snapshot.expression.count == 3, snapshot.expression[0] == .number("1"), snapshot.expression[1] == .operatorSymbol("/"),
                    case let .paren(content, _) = snapshot.expression[2] { squareDenominator = content }
            else { squareDenominator = nil }
            if let body = squareDenominator {
                let coefficients: [String]?
                do { coefficients = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: body, cursor: Cursor())) }
                catch is CancellationError { throw CancellationError() }
                catch { coefficients = nil }
                if let coefficients, let a = (1...9).first(where: { coefficients == ["0", String($0), "1"] }) {
                    return "(1/\(a))×(ln(|x|) - ln(|x + \(a)|)) + C"
                }
                if let coefficients, let a = (1...9).first(where: { coefficients == [String($0 * $0), String(2 * $0), "1"] }) {
                    return "-1/(x + \(a)) + C"
                }
                if let coefficients, coefficients.count == 3, coefficients[2] == "1" {
                    for a in 1...9 where coefficients[1] == String(2 * a) {
                        if let b = (1...9).first(where: { coefficients[0] == String(a * a + $0 * $0) }) {
                            return "(1/\(b))×atan((x + \(a))/\(b)) + C"
                        }
                    }
                }
            }
            let logarithmicDenominator: [FormulaNode]?
            if snapshot.expression.count == 1, case let .fraction(top, bottom) = snapshot.expression[0], top == [.number("1")] { logarithmicDenominator = bottom }
            else if snapshot.expression.count == 3, snapshot.expression[0] == .number("1"), snapshot.expression[1] == .operatorSymbol("/"),
                    case let .paren(content, _) = snapshot.expression[2] { logarithmicDenominator = content }
            else { logarithmicDenominator = nil }
            if let body = logarithmicDenominator, (body.count == 2 || (body.count == 3 && body[1] == .operatorSymbol("*"))),
               body[0] == .variable("x"), let last = body.last {
                let isNaturalLog: Bool
                switch last {
                case let .log(base, argument): isNaturalLog = base == nil && argument == [.variable("x")]
                case let .function(name, argument, _): isNaturalLog = name == "ln" && argument == [.variable("x")]
                default: isNaturalLog = false
                }
                if isNaturalLog { return "ln(|ln(x)|) + C" }
            }
            func positiveLinearCoefficient(_ nodes: [FormulaNode]) -> Int? {
                if nodes == [.variable("x")] { return 1 }
                guard (nodes.count == 2 || (nodes.count == 3 && nodes[1] == .operatorSymbol("*"))),
                      case let .number(text) = nodes[0], let value = Int(text), (1...5).contains(value),
                      text == String(value), nodes.last == .variable("x") else { return nil }
                return value
            }
            let exponentialProduct = snapshot.expression
            if (exponentialProduct.count == 2 || (exponentialProduct.count == 3 && exponentialProduct[1] == .operatorSymbol("*"))),
               case let .power(base, exponent) = exponentialProduct[0], base == [.variable("e")],
               let a = positiveLinearCoefficient(exponent), let last = exponentialProduct.last,
               case let .function(name, argument, _) = last, ["sin", "cos"].contains(name),
               let b = positiveLinearCoefficient(argument) {
                let phase = degrees ? "(\(b)×x)°" : "\(b)×x"
                let k = degrees ? "(\(b)×π/180)" : "\(b)"
                let divisor = degrees ? "(\(a * a) + (\(k))^2)" : "\(a * a + b * b)"
                let first = name == "sin" ? "sin" : "cos"
                let second = name == "sin" ? "cos" : "sin"
                let sign = name == "sin" ? " - " : " + "
                return "e^(\(a)×x)×(\(a)×\(first)(\(phase))\(sign)\(k)×\(second)(\(phase)))/(\(divisor)) + C"
            }
            func trigCoefficient(_ node: FormulaNode, function: String) -> Int? {
                guard case let .function(name, argument, _) = node, name == function else { return nil }
                if argument == [.variable("x")] { return 1 }
                guard (argument.count == 2 || (argument.count == 3 && argument[1] == .operatorSymbol("*"))),
                      case let .number(text) = argument[0], let value = Int(text), (1...5).contains(value),
                      text == String(value), argument.last == .variable("x") else { return nil }
                return value
            }
            if snapshot.expression.count == 1,
               case let .power(base, exponent) = snapshot.expression[0], exponent == [.number("3")], base.count == 1 {
                for name in ["sin", "cos"] {
                    if let a = trigCoefficient(base[0], function: name) {
                        let factor = degrees ? "180/(\(a)×π)" : "1/\(a)"
                        let phase = degrees ? "(\(a)×x)°" : "\(a)×x"
                        if name == "sin" { return "(\(factor))×(-cos(\(phase)) + (1/3)×cos(\(phase))^3) + C" }
                        return "(\(factor))×(sin(\(phase)) - (1/3)×sin(\(phase))^3) + C"
                    }
                }
            }
            let trigProduct = snapshot.expression
            if (trigProduct.count == 2 || (trigProduct.count == 3 && trigProduct[1] == .operatorSymbol("*"))),
               let last = trigProduct.last {
                for name in ["sin", "cos"] {
                    if let a = trigCoefficient(trigProduct[0], function: name), let b = trigCoefficient(last, function: name) {
                        func sineTerm(_ frequency: Int) -> String {
                            let factor = degrees ? "180/(\(2 * frequency)×π)" : "1/\(2 * frequency)"
                            let phase = degrees ? "(\(frequency)×x)°" : "\(frequency)×x"
                            return "(\(factor))×sin(\(phase))"
                        }
                        let first = a == b ? "(1/2)×x" : sineTerm(abs(a - b))
                        return first + (name == "sin" ? " - " : " + ") + sineTerm(a + b) + " + C"
                    }
                }
            }
            if (trigProduct.count == 2 || (trigProduct.count == 3 && trigProduct[1] == .operatorSymbol("*"))),
               let last = trigProduct.last,
               let a = trigCoefficient(trigProduct[0], function: "sin") ?? trigCoefficient(last, function: "sin"),
               let b = trigCoefficient(trigProduct[0], function: "cos") ?? trigCoefficient(last, function: "cos") {
                func cosineTerm(_ frequency: Int) -> String {
                    let factor = degrees ? "180/(\(2 * frequency)×π)" : "1/\(2 * frequency)"
                    let angle = degrees ? "(\(frequency)×x)°" : "\(frequency)×x"
                    return "(\(factor))×cos(\(angle))"
                }
                let sum = cosineTerm(a + b)
                if a == b { return "-\(sum) + C" }
                let difference = cosineTerm(abs(a - b))
                return "-\(sum)" + (a < b ? " + " : " - ") + difference + " + C"
            }
            let differenceNodes = snapshot.expression
            let differenceBody: [FormulaNode]?
            if differenceNodes.count == 1, case let .fraction(top, bottom) = differenceNodes[0], top == [.number("1")] { differenceBody = bottom }
            else if differenceNodes.count == 3, differenceNodes[0] == .number("1"), differenceNodes[1] == .operatorSymbol("/"),
                    case let .paren(content, _) = differenceNodes[2] { differenceBody = content }
            else { differenceBody = nil }
            if let body = differenceBody, body.count == 3,
               body[0] == .power([.variable("x")], [.number("2")]), body[1] == .operatorSymbol("-"),
               case let .number(text) = body[2], let value = Int(text), text == String(value),
               let a = (1...9).first(where: { $0 * $0 == value }) {
                return "(1/\(2 * a))×(ln(|x - \(a)|) - ln(|x + \(a)|)) + C"
            }
            let rationalNodes = snapshot.expression
            let squaredDenominator: FormulaNode?
            if rationalNodes.count == 1, case let .fraction(top, bottom) = rationalNodes[0],
               top == [.number("1")], bottom.count == 1 { squaredDenominator = bottom[0] }
            else if rationalNodes.count == 3, rationalNodes[0] == .number("1"),
                    rationalNodes[1] == .operatorSymbol("/") { squaredDenominator = rationalNodes[2] }
            else { squaredDenominator = nil }
            if case let .power(rawBase, exponent) = squaredDenominator, exponent == [.number("2")] {
                let base: [FormulaNode]
                if rawBase.count == 1, case let .paren(content, _) = rawBase[0] { base = content }
                else { base = rawBase }
                let square = FormulaNode.power([.variable("x")], [.number("2")])
                if base.count == 3, base[1] == .operatorSymbol("+") {
                    let constant = base[0] == square ? base[2] : base[2] == square ? base[0] : nil
                    if case let .number(text) = constant, let value = Int(text), text == String(value),
                       let a = (1...9).first(where: { $0 * $0 == value }) {
                        let angle = a == 1 ? "x" : "x/\(a)"
                        return "x/(\(2 * value)×(x^2 + \(value))) + (1/\(2 * a * value))×atan(\(angle)) + C"
                    }
                }
            }
            let powerProduct = snapshot.expression
            if (powerProduct.count == 2 || (powerProduct.count == 3 && powerProduct[1] == .operatorSymbol("*"))),
               case let .power(base, exponent) = powerProduct[0], base == [.variable("x")],
               exponent.count == 1, case let .number(degreeText) = exponent[0],
               let degree = Int(degreeText), (2...3).contains(degree), degreeText == String(degree),
               let last = powerProduct.last, case let .function(name, argument, _) = last, ["sin", "cos"].contains(name) {
                let coefficient: Int?
                if argument == [.variable("x")] { coefficient = 1 }
                else if (argument.count == 2 || (argument.count == 3 && argument[1] == .operatorSymbol("*"))),
                        case let .number(text) = argument[0], let value = Int(text),
                        (1...5).contains(value), text == String(value), argument.last == .variable("x") { coefficient = value }
                else { coefficient = nil }
                if let a = coefficient {
                    let phase = degrees ? "(\(a)×x)°" : "\(a)×x"
                    let functions = name == "sin" ? ["cos", "sin", "cos", "sin"] : ["sin", "cos", "sin", "cos"]
                    let signs = name == "sin" ? [true, false, false, true] : [false, false, true, true]
                    var numerator = 1, denominator = 1, degreeScale = 1
                    var result = ""
                    for i in 0...degree {
                        if i > 0 { numerator *= degree - i + 1 }
                        denominator *= a
                        if degrees { degreeScale *= 180 }
                        let top = numerator * degreeScale
                        let bottom = degrees ? "\(denominator)×π" + (i == 0 ? "" : "^\(i + 1)") : String(denominator)
                        let power = degree - i
                        let variable = power == 0 ? "" : power == 1 ? "×x" : "×x^\(power)"
                        let term = "(\(top)/(\(bottom)))\(variable)×\(functions[i])(\(phase))"
                        result += result.isEmpty ? (signs[i] ? "-" : "") + term : (signs[i] ? " - " : " + ") + term
                    }
                    return result + " + C"
                }
            }
            let product = snapshot.expression
            if (product.count == 2 || (product.count == 3 && product[1] == .operatorSymbol("*"))),
               product[0] == .variable("x"), let last = product.last,
               case let .function(name, argument, _) = last, ["sin", "cos"].contains(name) {
                let coefficient: Int?
                if argument == [.variable("x")] { coefficient = 1 }
                else if (argument.count == 2 || (argument.count == 3 && argument[1] == .operatorSymbol("*"))),
                        case let .number(text) = argument[0], let value = Int(text),
                        (1...5).contains(value), text == String(value), argument.last == .variable("x") { coefficient = value }
                else { coefficient = nil }
                if let a = coefficient {
                    let phase = degrees ? "(\(a)×x)°" : "\(a)×x"
                    let first = degrees ? "180/(\(a)×π)" : "1/\(a)"
                    let second = degrees ? "32400/(\(a * a)×π^2)" : "1/\(a * a)"
                    if name == "sin" { return "-(\(first))×x×cos(\(phase)) + (\(second))×sin(\(phase)) + C" }
                    return "(\(first))×x×sin(\(phase)) + (\(second))×cos(\(phase)) + C"
                }
            }
            func trigSquareCoefficient(_ node: FormulaNode, name: String) -> Int? {
                guard case let .power(base, exponent) = node, exponent == [.number("2")], base.count == 1,
                      case let .function(function, argument, _) = base[0], function == name else { return nil }
                if argument == [.variable("x")] { return 1 }
                guard (argument.count == 2 || (argument.count == 3 && argument[1] == .operatorSymbol("*"))),
                      case let .number(text) = argument[0], let value = Int(text),
                      (1...5).contains(value), text == String(value), argument.last == .variable("x") else { return nil }
                return value
            }
            let trigNodes = snapshot.expression
            var coefficient: Int?
            var subtractX = false
            if trigNodes.count == 1, let value = trigSquareCoefficient(trigNodes[0], name: "tan") {
                coefficient = value; subtractX = true
            } else if trigNodes.count == 1, case let .fraction(numerator, denominator) = trigNodes[0],
                      numerator == [.number("1")], denominator.count == 1 {
                coefficient = trigSquareCoefficient(denominator[0], name: "cos")
            } else if trigNodes.count == 3, trigNodes[0] == .number("1"), trigNodes[1] == .operatorSymbol("/") {
                coefficient = trigSquareCoefficient(trigNodes[2], name: "cos")
            }
            if let coefficient {
                let factor = degrees ? "180/(\(coefficient)×π)" : "1/\(coefficient)"
                let angle = "\(coefficient)×x"
                let phase = degrees ? "(\(angle))°" : angle
                return "(\(factor))×tan(\(phase))" + (subtractX ? " - x + C" : " + C")
            }
            let rootDenominator: FormulaNode?
            if snapshot.expression.count == 1,
               case let .fraction(numerator, denominator) = snapshot.expression[0],
               numerator == [.number("1")], denominator.count == 1 { rootDenominator = denominator[0] }
            else if snapshot.expression.count == 3, snapshot.expression[0] == .number("1"),
                    snapshot.expression[1] == .operatorSymbol("/") { rootDenominator = snapshot.expression[2] }
            else { rootDenominator = nil }
            if case let .radical(index, body) = rootDenominator,
               (index == nil || index == [.number("2")]), body.count == 3,
               body[1] == .operatorSymbol("-"), body[2] == .power([.variable("x")], [.number("2")]),
               case let .number(text) = body[0], let value = Int(text), text == String(value),
               let root = (1...9).first(where: { $0 * $0 == value }) {
                return root == 1 ? "asin(x) + C" : "asin(x/\(root)) + C"
            }
            if snapshot.expression.count == 1,
               case let .radical(index, body) = snapshot.expression[0],
               (index == nil || index == [.number("2")]), body.count == 3, body[1] == .operatorSymbol("+") {
                let constant = body[0] == .variable("x") ? body[2] : body[2] == .variable("x") ? body[0] : nil
                if case let .number(text) = constant, let value = Int(text),
                   (1...9).contains(value), text == String(value) {
                    return "(2/3)×(x + \(value))×sqrt(x + \(value)) + C"
                }
            }
            if snapshot.expression.count == 1,
               case let .function("tanh", argument, _) = snapshot.expression[0] {
                let coefficient: Int?
                if argument == [.variable("x")] { coefficient = 1 }
                else if (argument.count == 2 || (argument.count == 3 && argument[1] == .operatorSymbol("*"))),
                        case let .number(text) = argument[0], let value = Int(text),
                        (1...5).contains(value), text == String(value), argument.last == .variable("x") {
                    coefficient = value
                } else { coefficient = nil }
                if let coefficient {
                    return "(1/\(coefficient))×ln(cosh(\(coefficient)×x)) + C"
                }
            }
            func quadraticRadicalConstant(_ node: FormulaNode) -> Int? {
                guard case let .radical(index, radicand) = node,
                      index == nil || index == [.number("2")], radicand.count == 3,
                      radicand[1] == .operatorSymbol("+") else { return nil }
                let square = FormulaNode.power([.variable("x")], [.number("2")])
                let constant = radicand[0] == square ? radicand[2] : radicand[2] == square ? radicand[0] : nil
                guard case let .number(text) = constant, let value = Int(text),
                      (1...9).contains(value), text == String(value) else { return nil }
                return value
            }
            let nodes = snapshot.expression
            if (nodes.count == 2 || (nodes.count == 3 && nodes[1] == .operatorSymbol("*"))),
               nodes[0] == .variable("x"), let last = nodes.last,
               let constant = quadraticRadicalConstant(last) {
                return "(1/3)×(x^2 + \(constant))×sqrt(x^2 + \(constant)) + C"
            }
            let divisor: FormulaNode?
            if nodes.count == 1, case let .fraction(numerator, denominator) = nodes[0],
               numerator == [.variable("x")], denominator.count == 1 { divisor = denominator[0] }
            else if nodes.count == 3, nodes[0] == .variable("x"), nodes[1] == .operatorSymbol("/") { divisor = nodes[2] }
            else { divisor = nil }
            if let divisor, let constant = quadraticRadicalConstant(divisor) {
                return "sqrt(x^2 + \(constant)) + C"
            }
            if snapshot.expression.count == 1,
               case let .power(base, exponent) = snapshot.expression[0],
               exponent == [.number("2")], base.count == 1,
               case let .function(name, argument, _) = base[0], ["sin", "cos"].contains(name) {
                let coefficient: Int?
                if argument == [.variable("x")] { coefficient = 1 }
                else if (argument.count == 2 || (argument.count == 3 && argument[1] == .operatorSymbol("*"))),
                        case let .number(text) = argument[0], let value = Int(text),
                        (1...5).contains(value), text == String(value), argument.last == .variable("x") {
                    coefficient = value
                } else { coefficient = nil }
                if let coefficient {
                    let angle = "\(2 * coefficient)×x"
                    let factor = degrees ? "45/(\(coefficient)×π)" : "1/\(4 * coefficient)"
                    let phase = degrees ? "(\(angle))°" : angle
                    let sign = name == "sin" ? " - " : " + "
                    return "(1/2)×x\(sign)(\(factor))×sin(\(phase)) + C"
                }
            }
            func logarithmCoefficient(_ node: FormulaNode) -> Int? {
                let argument: [FormulaNode]
                switch node {
                case let .log(base, body) where base == nil: argument = body
                case let .function("ln", body, _): argument = body
                default: return nil
                }
                if argument == [.variable("x")] { return 1 }
                guard (argument.count == 2 || argument.count == 3),
                      case let .number(text) = argument[0], let coefficient = Int(text),
                      (1...9).contains(coefficient), text == String(coefficient),
                      argument.last == .variable("x"),
                      argument.count == 2 || argument[1] == .operatorSymbol("*") else { return nil }
                return coefficient
            }
            func logarithmText(_ coefficient: Int) -> String {
                coefficient == 1 ? "ln(x)" : "ln(\(coefficient)×x)"
            }
            if snapshot.expression.count == 1, let coefficient = logarithmCoefficient(snapshot.expression[0]) {
                return "x×\(logarithmText(coefficient)) - x + C"
            }
            if (nodes.count == 2 || (nodes.count == 3 && nodes[1] == .operatorSymbol("*"))),
               let last = nodes.last, case let .power(base, rawExponent) = last, base == [.variable("e")] {
                let degree: Int?
                if nodes[0] == .variable("x") { degree = 1 }
                else if case let .power(base, exponent) = nodes[0], base == [.variable("x")],
                        exponent.count == 1, case let .number(text) = exponent[0],
                        let value = Int(text), (1...3).contains(value), text == String(value) { degree = value }
                else { degree = nil }
                var exponent = rawExponent[...]
                var sign = 1
                if exponent.first == .operatorSymbol("-") { sign = -1; exponent = exponent.dropFirst() }
                var magnitude = 1
                if let first = exponent.first, case let .number(text) = first,
                   let value = Int(text), (1...5).contains(value), text == String(value) {
                    magnitude = value
                    exponent = exponent.dropFirst()
                    if exponent.first == .operatorSymbol("*") { exponent = exponent.dropFirst() }
                }
                if let degree, exponent.count == 1, exponent.first == .variable("x") {
                    func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
                    var numerator = 1
                    var denominator = 1
                    var terms = ""
                    for index in 0...degree {
                        if index > 0 { numerator *= degree - index + 1 }
                        denominator *= magnitude
                        let negative = !index.isMultiple(of: 2) != (sign < 0 && (index + 1) % 2 != 0)
                        let common = gcd(numerator, denominator)
                        let top = numerator / common, bottom = denominator / common
                        let factor = bottom == 1 ? String(top) : "\(top)/\(bottom)"
                        let power = degree - index
                        let suffix = power == 0 ? "" : power == 1 ? "×x" : "×x^\(power)"
                        let term = "(\(factor))\(suffix)"
                        terms += terms.isEmpty ? (negative ? "-" : "") + term : (negative ? " - " : " + ") + term
                    }
                    let phase = sign < 0 ? "-\(magnitude)×x" : "\(magnitude)×x"
                    return "e^(\(phase))×(\(terms)) + C"
                }
            }
            if (nodes.count == 2 || (nodes.count == 3 && nodes[1] == .operatorSymbol("*"))),
               let last = nodes.last, let coefficient = logarithmCoefficient(last) {
                let degree: Int?
                if nodes[0] == .variable("x") { degree = 1 }
                else if case let .power(base, exponent) = nodes[0], base == [.variable("x")],
                        exponent.count == 1, case let .number(text) = exponent[0],
                        let value = Int(text), (1...9).contains(value), text == String(value) { degree = value }
                else { degree = nil }
                if let degree {
                    let integratedDegree = degree + 1
                    return "(1/\(integratedDegree))×x^\(integratedDegree)×\(logarithmText(coefficient)) - (1/\(integratedDegree * integratedDegree))×x^\(integratedDegree) + C"
                }
            }
            var quadraticDenominator: [FormulaNode]?
            var quadraticNumerator: [FormulaNode]?
            if snapshot.expression.count == 1,
               case let .fraction(numerator, bottom) = snapshot.expression[0] {
                quadraticNumerator = numerator
                quadraticDenominator = bottom
            } else if snapshot.expression.count == 3,
                      snapshot.expression[1] == .operatorSymbol("/"),
                      case let .paren(content, _) = snapshot.expression[2] {
                quadraticNumerator = [snapshot.expression[0]]
                quadraticDenominator = content
            }
            if let terms = quadraticDenominator, terms.count == 3, terms[1] == .operatorSymbol("+") {
                let square = FormulaNode.power([.variable("x")], [.number("2")])
                let constant = terms[0] == square ? terms[2] : terms[2] == square ? terms[0] : nil
                if let constant, case let .number(text) = constant, let value = Int(text), text == String(value) {
                    let numerator: [FormulaNode]?
                    if let raw = quadraticNumerator, raw.count == 1, case let .paren(content, _) = raw[0] { numerator = content }
                    else { numerator = quadraticNumerator }
                    if let numerator, numerator.count == 3, numerator[1] == .operatorSymbol("+"),
                       let a = (1...9).first(where: { $0 * $0 == value }) {
                        let offset = numerator[0] == .variable("x") ? numerator[2] : numerator[2] == .variable("x") ? numerator[0] : nil
                        if case let .number(text) = offset, let c = Int(text), (1...9).contains(c), text == String(c) {
                            let angle = a == 1 ? "x" : "x/\(a)"
                            return "(1/2)×ln(x^2 + \(value)) + (\(c)/\(a))×atan(\(angle)) + C"
                        }
                    }
                    if quadraticNumerator == [.variable("x")], (1...81).contains(value) {
                        return "(1/2)×ln(x^2 + \(value)) + C"
                    }
                    let cube = FormulaNode.power([.variable("x")], [.number("3")])
                    if quadraticNumerator == [cube], (1...81).contains(value) {
                        let factor = value.isMultiple(of: 2) ? String(value / 2) : "\(value)/2"
                        return "(1/2)×x^2 - (\(factor))×ln(x^2 + \(value)) + C"
                    }
                    if quadraticNumerator == [square],
                       let root = (1...9).first(where: { $0 * $0 == value }) {
                        if root == 1 { return "x - atan(x) + C" }
                        return "x - \(root)×atan(x/\(root)) + C"
                    }
                    if quadraticNumerator == [.number("1")],
                       let root = (1...9).first(where: { $0 * $0 == value }) {
                        if root == 1 { return "atan(x) + C" }
                        return "(1/\(root))×atan(x/\(root)) + C"
                    }
                }
            }
            if snapshot.expression.count == 1,
               case let .power(base, exponent) = snapshot.expression[0], base == [.variable("x")],
               exponent.count == 1, case let .fraction(numerator, denominator) = exponent[0],
               numerator.count == 1, case let .number(text) = numerator[0], denominator == [.number("2")],
               let value = Int(text), (1...15).contains(value), !value.isMultiple(of: 2), text == String(value) {
                let exponent = (value + 1) / 2
                let factor = "(2/\(value + 2))"
                let integerPower = exponent == 1 ? "x" : "x^\(exponent)"
                return "\(factor)×\(integerPower)×sqrt(x) + C"
            }
            func isSquareRootOfX(_ node: FormulaNode) -> Bool {
                guard case let .radical(index, radicand) = node else { return false }
                return (index == nil || index == [.number("2")]) && radicand == [.variable("x")]
            }
            if snapshot.expression.count == 1, isSquareRootOfX(snapshot.expression[0]) {
                return "(2/3)×x×sqrt(x) + C"
            }
            if snapshot.expression.count == 1,
               case let .fraction(numerator, denominator) = snapshot.expression[0],
               numerator == [.number("1")], denominator.count == 1, isSquareRootOfX(denominator[0]) {
                return "2×sqrt(x) + C"
            }
            if snapshot.expression.count == 3, snapshot.expression[0] == .number("1"),
               snapshot.expression[1] == .operatorSymbol("/"), isSquareRootOfX(snapshot.expression[2]) {
                return "2×sqrt(x) + C"
            }
            let denominator: FormulaNode?
            if snapshot.expression.count == 1,
               case let .fraction(numerator, bottom) = snapshot.expression[0],
               numerator == [.number("1")], bottom.count == 1 {
                denominator = bottom[0]
            } else if snapshot.expression.count == 3,
                      snapshot.expression[0] == .number("1"), snapshot.expression[1] == .operatorSymbol("/") {
                denominator = snapshot.expression[2]
            } else { denominator = nil }
            if case let .power(base, exponent) = denominator,
               base == [.variable("x")], exponent.count == 1,
               case let .number(text) = exponent[0], let power = Int(text),
               (1...16).contains(power), text == String(power) {
                if power == 1 { return "ln(|x|) + C" }
                if power == 2 { return "-1/x + C" }
                return "-(1/\(power - 1))×(1/x^\(power - 1)) + C"
            }
        }
        // Split only top-level additive operators; nested expressions remain intact.
        // Polynomial-only input retains its existing canonical polynomial formatting.
        func containsSpecialTerm(_ node: FormulaNode) -> Bool {
            if case .function = node { return true }
            if case let .power(base, _) = node, base == [.variable("e")] { return true }
            if case let .paren(nodes, _) = node { return nodes.contains(where: containsSpecialTerm) }
            if case let .fraction(numerator, _) = node { return numerator.contains(where: containsSpecialTerm) }
            return false
        }
        let hasSpecialTerm = snapshot.expression.contains(where: containsSpecialTerm)
        if hasSpecialTerm {
            if snapshot.expression.count == 1, case let .paren(nodes, _) = snapshot.expression[0] {
                return try integrate(EditorSnapshot(expression: nodes, cursor: Cursor()), degrees: degrees, allowRestrictedDomain: false)
            }
            var pieces: [([FormulaNode], Bool)] = []
            var current: [FormulaNode] = []
            var negative = false
            for node in snapshot.expression {
                var binary = false
                if case let .operatorSymbol(op) = node, op == "+" || op == "-", let previous = current.last {
                    if case .operatorSymbol = previous {} else { binary = true }
                    if binary {
                        pieces.append((current, negative))
                        current = []
                        negative = op == "-"
                    }
                }
                if !binary { current.append(node) }
            }
            if !pieces.isEmpty {
                guard !current.isEmpty else { throw ExactCalculation.Failure.unsupported }
                pieces.append((current, negative))
                var result = ""
                for (nodes, subtract) in pieces {
                    try Task<Never, Never>.checkCancellation()
                    let primitive = try integrate(EditorSnapshot(expression: nodes, cursor: Cursor()), degrees: degrees, allowRestrictedDomain: false)
                    let body = String(primitive.dropLast(4))
                    result += result.isEmpty ? (subtract ? "-(\(body))" : "(\(body))") : (subtract ? " - (\(body))" : " + (\(body))")
                }
                return result + " + C"
            }
            if snapshot.expression.count > 1, case let .operatorSymbol(sign) = snapshot.expression[0], sign == "+" || sign == "-" {
                let primitive = try integrate(EditorSnapshot(expression: Array(snapshot.expression.dropFirst()), cursor: Cursor()), degrees: degrees, allowRestrictedDomain: false)
                return (sign == "-" ? "-(\(primitive.dropLast(4)))" : String(primitive.dropLast(4))) + " + C"
            }
            let nodes = snapshot.expression
            if nodes.count == 1, case let .fraction(numerator, denominator) = nodes[0] {
                let coefficients = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: denominator, cursor: Cursor()))
                guard coefficients.count == 1 else { throw ExactCalculation.Failure.unsupported }
                let reciprocal = try ExactCalculation.evaluate(EditorSnapshot(expression: [.number("1"), .operatorSymbol("/"), operand(coefficients[0])], cursor: Cursor()))
                let primitive = try integrate(EditorSnapshot(expression: numerator, cursor: Cursor()), degrees: degrees, allowRestrictedDomain: false)
                return "(\(reciprocal))×(\(primitive.dropLast(4))) + C"
            }
            let implicit = nodes.count == 2
            let explicit = nodes.count == 3 && nodes[1] == .operatorSymbol("*")
            if (implicit || explicit), let last = nodes.last, containsSpecialTerm(last) {
                let coefficients = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: [nodes[0]], cursor: Cursor()))
                guard coefficients.count == 1 else { throw ExactCalculation.Failure.unsupported }
                let primitive = try integrate(EditorSnapshot(expression: [last], cursor: Cursor()), degrees: degrees, allowRestrictedDomain: false)
                return "(\(coefficients[0]))×(\(primitive.dropLast(4))) + C"
            }
            let divide = nodes.count == 3 && nodes[1] == .operatorSymbol("/")
            if (implicit || explicit || divide), containsSpecialTerm(nodes[0]), let last = nodes.last {
                let coefficients = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: [last], cursor: Cursor()))
                guard coefficients.count == 1 else { throw ExactCalculation.Failure.unsupported }
                let factor = divide ? try ExactCalculation.evaluate(EditorSnapshot(expression: [.number("1"), .operatorSymbol("/"), operand(coefficients[0])], cursor: Cursor())) : coefficients[0]
                let primitive = try integrate(EditorSnapshot(expression: [nodes[0]], cursor: Cursor()), degrees: degrees, allowRestrictedDomain: false)
                return "(\(factor))×(\(primitive.dropLast(4))) + C"
            }
            if nodes.count > 3 {
                var index = 0
                var operation = "*"
                var factor = "1"
                var special: FormulaNode?
                while index < nodes.count {
                    try Task<Never, Never>.checkCancellation()
                    var sign = false
                    while index < nodes.count, case let .operatorSymbol(op) = nodes[index], op == "+" || op == "-" {
                        if op == "-" { sign.toggle() }
                        index += 1
                    }
                    guard index < nodes.count else { throw ExactCalculation.Failure.incomplete }
                    let node = nodes[index]
                    if case .operatorSymbol = node { throw ExactCalculation.Failure.unsupported }
                    if containsSpecialTerm(node) {
                        guard special == nil, operation == "*" else { throw ExactCalculation.Failure.unsupported }
                        special = node
                        if sign { factor = try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(factor), .operatorSymbol("*"), operand("-1")], cursor: Cursor())) }
                    } else {
                        let parts = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: [node], cursor: Cursor()))
                        guard parts.count == 1 else { throw ExactCalculation.Failure.unsupported }
                        let value = sign ? try ExactCalculation.evaluate(EditorSnapshot(expression: [operand("-1"), .operatorSymbol("*"), operand(parts[0])], cursor: Cursor())) : parts[0]
                        factor = try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(factor), .operatorSymbol(operation), operand(value)], cursor: Cursor()))
                    }
                    index += 1
                    operation = "*"
                    if index < nodes.count, case let .operatorSymbol(op) = nodes[index] {
                        guard op == "*" || op == "/" else { throw ExactCalculation.Failure.unsupported }
                        operation = op
                        index += 1
                        guard index < nodes.count else { throw ExactCalculation.Failure.incomplete }
                    }
                }
                guard let special else { throw ExactCalculation.Failure.unsupported }
                let primitive = try integrate(EditorSnapshot(expression: [special], cursor: Cursor()), degrees: degrees, allowRestrictedDomain: false)
                return "(\(factor))×(\(primitive.dropLast(4))) + C"
            }
        }
        if snapshot.expression.count == 1,
           case let .function(name, argument, _) = snapshot.expression[0], ["sin", "cos", "sinh", "cosh"].contains(name) {
            let hyperbolic = name == "sinh" || name == "cosh"
            let useDegrees = degrees && !hyperbolic
            let parts = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: argument, cursor: Cursor()))
            guard parts.count <= 2 else { throw ExactCalculation.Failure.unsupported }
            let offset = parts[0], scale = parts.count == 2 ? parts[1] : "0"
            if scale == "0" {
                if offset == "0" { return name == "sin" || name == "sinh" ? "0 + C" : "x + C" }
                let constant = useDegrees ? "(\(offset))°" : offset
                return "(\(name)(\(constant)))×x + C"
            }
            let expression: [FormulaNode] = [.number(useDegrees ? "180" : "1"), .operatorSymbol("/"), operand(scale)]
            let factor = try ExactCalculation.evaluate(EditorSnapshot(expression: expression, cursor: Cursor()))
            let negative = factor.hasPrefix("-") != (name == "sin")
            let magnitude = factor.hasPrefix("-") ? String(factor.dropFirst()) : factor
            let phase = linearText(scale: scale, offset: offset)
            let angle = useDegrees ? "(\(phase))°" : phase
            let inverseName = name == "sin" ? "cos" : name == "cos" ? "sin" : name == "sinh" ? "cosh" : "sinh"
            let function = inverseName + "(\(angle))"
            let prefix: String
            if useDegrees { prefix = "(\(magnitude)/π)×" }
            else { prefix = magnitude == "1" ? "" : "(\(magnitude))×" }
            return (negative ? "-" : "") + prefix + function + " + C"
        }
        if snapshot.expression.count == 1,
           case let .power(base, exponent) = snapshot.expression[0], base == [.variable("e")] {
            let parts = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: exponent, cursor: Cursor()))
            guard parts.count <= 2 else { throw ExactCalculation.Failure.unsupported }
            let offset = parts[0], scale = parts.count == 2 ? parts[1] : "0"
            if scale == "0" { return offset == "0" ? "x + C" : "(e^(\(offset)))×x + C" }
            let expression: [FormulaNode] = [.number("1"), .operatorSymbol("/"), operand(scale)]
            let factor = try ExactCalculation.evaluate(EditorSnapshot(expression: expression, cursor: Cursor()))
            let body = "e^(\(linearText(scale: scale, offset: offset)))"
            if factor == "1" { return body + " + C" }
            if factor == "-1" { return "-" + body + " + C" }
            return "(\(factor))×" + body + " + C"
        }
        let coefficients = try PolynomialIntegral.normalizedCoefficients(for: snapshot)
        var terms: [String] = []
        for (index, coefficient) in coefficients.enumerated() where coefficient != "0" {
            try Task<Never, Never>.checkCancellation()
            let degree = index + 1
            let expression: [FormulaNode] = [operand(coefficient), .operatorSymbol("/"), .number(String(degree))]
            let integrated = try ExactCalculation.evaluate(EditorSnapshot(expression: expression, cursor: Cursor()))
            let negative = integrated.hasPrefix("-")
            let magnitude = negative ? String(integrated.dropFirst()) : integrated
            let variable = degree == 1 ? "x" : "x^\(degree)"
            let body = magnitude == "1" ? variable : "(\(magnitude))×\(variable)"
            if terms.isEmpty { terms.append((negative ? "-" : "") + body) }
            else { terms.append((negative ? " - " : " + ") + body) }
        }
        return (terms.isEmpty ? "0" : terms.joined()) + " + C"
    }
}
