/// Verified, deliberately narrow explanations for basic derivatives.
public enum DerivativeExplanation {
    private static func scaledPowerSteps(_ body: [FormulaNode], kernelResult: String) -> [String]? {
        var nodes = body[...]
        var sign = 1
        if nodes.first == .operatorSymbol("-") { sign = -1; nodes = nodes.dropFirst() }
        var magnitude = 1
        if let first = nodes.first, case let .number(coefficientText) = first {
            guard (1...2).contains(coefficientText.utf8.count), coefficientText.utf8.allSatisfy({ (48...57).contains($0) }), let parsed = Int(coefficientText) else { return nil }
            magnitude = parsed
            nodes = nodes.dropFirst()
            if nodes.first == .operatorSymbol("*") { nodes = nodes.dropFirst() }
        } else if sign != -1 { return nil }
        guard let powerNode = nodes.first, case let .power(base, exponent) = powerNode,
              base == [.variable("x")], exponent.count == 1, case let .number(powerText) = exponent[0],
              !powerText.isEmpty, powerText.utf8.count <= 2, powerText.utf8.allSatisfy({ (48...57).contains($0) }),
              let power = Int(powerText), (1...16).contains(power) else { return nil }
        nodes = nodes.dropFirst()
        var constant: Int?
        if !nodes.isEmpty {
            guard nodes.count == 2, let operation = nodes.first,
                  operation == .operatorSymbol("+") || operation == .operatorSymbol("-"),
                  case let .number(text) = nodes.last, (1...2).contains(text.utf8.count),
                  text.utf8.allSatisfy({ (48...57).contains($0) }), let parsed = Int(text) else { return nil }
            constant = parsed
        }
        let coefficient = sign * magnitude
        let derivativeCoefficient = coefficient * power
        let expected: String
        if derivativeCoefficient == 0 { expected = "0" }
        else if power == 1 { expected = String(derivativeCoefficient) }
        else if power == 2 { expected = "\(derivativeCoefficient)*x" }
        else { expected = "\(derivativeCoefficient)*x**\(power - 1)" }
        guard kernelResult == expected else { return nil }
        let final: String
        if derivativeCoefficient == 0 || power == 1 { final = String(derivativeCoefficient) }
        else if power == 2 { final = "\(derivativeCoefficient)x" }
        else { final = "\(derivativeCoefficient)x^(\(power - 1))" }
        var steps = ["应用常数倍法则：(a·f(x))′ = a·f′(x)。",
                     "应用幂法则：(x^\(power))′ = \(power)·x^(\(power)−1)。"]
        if let constant { steps.append("常数 \(constant) 的导数为 0。") }
        steps.append("代入并化简，整个表达式的导数为 \(final)。")
        return steps
    }

    private static func powerPlusConstantSteps(_ body: [FormulaNode], kernelResult: String) -> [String]? {
        guard body.count == 3, case let .power(base, exponent) = body[0],
              base == [.variable("x")], exponent.count == 1,
              case let .number(powerText) = exponent[0], !powerText.isEmpty,
              powerText.utf8.count <= 2, powerText.utf8.allSatisfy({ (48...57).contains($0) }),
              let power = Int(powerText), (1...16).contains(power),
              body[1] == .operatorSymbol("+") || body[1] == .operatorSymbol("-"),
              case let .number(constantText) = body[2], (1...2).contains(constantText.utf8.count),
              constantText.utf8.allSatisfy({ (48...57).contains($0) }), let constant = Int(constantText) else { return nil }
        let expected = power == 1 ? "1" : power == 2 ? "2*x" : "\(power)*x**\(power - 1)"
        guard kernelResult == expected else { return nil }
        let result = power == 1 ? "1" : power == 2 ? "2x" : "\(power)x^(\(power - 1))"
        return ["应用加减法求导法则：各项分别求导。",
                "幂函数求导得到 (x^\(power))′ = \(result)。",
                "常数 \(constant) 的导数为 0，所以整个表达式的导数为 \(result)。"]
    }

    private static func linearSteps(_ body: [FormulaNode], kernelResult: String) -> [String]? {
        var nodes = body[...]
        var sign = 1
        if nodes.first == .operatorSymbol("-") { sign = -1; nodes = nodes.dropFirst() }
        var magnitude = 1
        if let first = nodes.first, case let .number(text) = first {
            guard (1...2).contains(text.utf8.count), text.utf8.allSatisfy({ (48...57).contains($0) }), let value = Int(text) else { return nil }
            magnitude = value
            nodes = nodes.dropFirst()
            if nodes.first == .operatorSymbol("*") { nodes = nodes.dropFirst() }
        }
        guard nodes.first == .variable("x") else { return nil }
        nodes = nodes.dropFirst()
        let coefficient = sign * magnitude
        guard kernelResult == String(coefficient) else { return nil }
        if nodes.isEmpty {
            return ["应用常数倍法则：(a·f(x))′ = a·f′(x)。",
                    "自变量的导数为 1，所以 (\(coefficient)x)′ = \(coefficient)·1 = \(coefficient)。"]
        }
        guard nodes.count == 2, let operation = nodes.first,
              operation == .operatorSymbol("+") || operation == .operatorSymbol("-"),
              case let .number(constantText) = nodes.last, (1...2).contains(constantText.utf8.count), constantText.utf8.allSatisfy({ (48...57).contains($0) }),
              let constant = Int(constantText) else { return nil }
        let symbol = operation == .operatorSymbol("+") ? "+" : "−"
        return ["应用加减法求导法则：各项分别求导。",
                "常数倍法则给出 (\(coefficient)x)′ = \(coefficient)；常数 \(constant) 的导数为 0。",
                "所以 (\(coefficient)x \(symbol) \(constant))′ = \(coefficient) \(symbol) 0 = \(coefficient)。"]
    }

    private static func constantFirstLinearSteps(_ body: [FormulaNode], kernelResult: String) -> [String]? {
        var nodes = body[...]
        var constantSign = 1
        if nodes.first == .operatorSymbol("-") { constantSign = -1; nodes = nodes.dropFirst() }
        guard let first = nodes.first, case let .number(text) = first,
              (1...2).contains(text.utf8.count), text.utf8.allSatisfy({ (48...57).contains($0) }), let constant = Int(text) else { return nil }
        nodes = nodes.dropFirst()
        guard let operation = nodes.first, operation == .operatorSymbol("+") || operation == .operatorSymbol("-") else { return nil }
        nodes = nodes.dropFirst()
        var magnitude = 1
        if let first = nodes.first, case let .number(text) = first {
            guard (1...2).contains(text.utf8.count), text.utf8.allSatisfy({ (48...57).contains($0) }), let value = Int(text) else { return nil }
            magnitude = value
            nodes = nodes.dropFirst()
            if nodes.first == .operatorSymbol("*") { nodes = nodes.dropFirst() }
        }
        guard nodes.count == 1, nodes.first == .variable("x") else { return nil }
        let coefficient = operation == .operatorSymbol("-") ? -magnitude : magnitude
        guard kernelResult == String(coefficient) else { return nil }
        return ["应用加减法求导法则：各项分别求导。",
                "常数 \(constantSign * constant) 的导数为 0，(\(coefficient)x)′ = \(coefficient)。",
                "因此整个表达式的导数为 \(coefficient)。"]
    }

    private static func positiveQuadraticConstant(_ nodes: [FormulaNode]) -> Int? {
        guard nodes.count == 3, nodes[1] == .operatorSymbol("+") else { return nil }
        let square = FormulaNode.power([.variable("x")], [.number("2")])
        let candidate: FormulaNode
        if nodes[0] == square { candidate = nodes[2] }
        else if nodes[2] == square { candidate = nodes[0] }
        else { return nil }
        guard case let .number(text) = candidate, (1...2).contains(text.utf8.count),
              text.utf8.allSatisfy({ (48...57).contains($0) }),
              let value = Int(text), (1...99).contains(value) else { return nil }
        return value
    }

    public static func steps(for snapshot: EditorSnapshot, kernelResult: String, degrees: Bool = true) -> [String]? {
        guard snapshot.expression.count == 1,
              case let .derivative(variable, body) = snapshot.expression[0], variable == "x",
              !body.isEmpty, (try? SymbolicDerivativeRequest.compile(snapshot, degrees: degrees)) != nil else { return nil }
        if body.count == 2, body[0] == .operatorSymbol("-") || body[0] == .operatorSymbol("+") {
            switch body[1] {
            case .number, .variable("e"), .variable("pi"), .variable("π"):
                guard kernelResult == "0" else { return nil }
                return ["带正负号的常数不随 x 变化。", "常数的导数为 0。"]
            default: break
            }
        }
        if body.count > 1 {
            return scaledPowerSteps(body, kernelResult: kernelResult) ?? powerPlusConstantSteps(body, kernelResult: kernelResult) ?? linearSteps(body, kernelResult: kernelResult) ?? constantFirstLinearSteps(body, kernelResult: kernelResult)
        }
        let logArgument: [FormulaNode]?
        switch body[0] {
        case let .log(base, argument) where base == nil: logArgument = argument
        case let .function("ln", argument, _): logArgument = argument
        default: logArgument = nil
        }
        if let argument = logArgument, let constant = positiveQuadraticConstant(argument),
           kernelResult == "2*x/(\(constant) + x**2)" {
            let reorder = argument[0] == .power([.variable("x")], [.number("2")]) ? [] : ["利用加法交换律：\(constant) + x² = x² + \(constant)。"]
            return reorder + ["对所有实数 x，x² ≥ 0，故 x² + \(constant) > 0，对数有定义。",
                    "令 u = x² + \(constant)，则 u′ = 2x。",
                    "应用链式法则：(ln u)′ = u′/u。",
                    "代入得到导数：2x/(x² + \(constant))。"]
        }
        if case let .radical(index, radicand) = body[0],
           (index == nil || index == [.number("2")]),
           let constant = positiveQuadraticConstant(radicand),
           kernelResult == "x/sqrt(\(constant) + x**2)" {
            let reorder = radicand[0] == .power([.variable("x")], [.number("2")]) ? [] : ["利用加法交换律：\(constant) + x² = x² + \(constant)。"]
            return reorder + ["对所有实数 x，x² ≥ 0，故 x² + \(constant) > 0，根式处处可导。",
                    "令 u = x² + \(constant)，则 u′ = 2x。",
                    "应用链式法则：(√u)′ = u′/(2√u)。",
                    "代入并约分得到导数：x/√(x² + \(constant))。"]
        }
        if case let .function(name, argument, _) = body[0],
           (name == "sin" || name == "cos"), argument.count == 1,
           case let .power(base, exponent) = argument[0], base == [.variable("x")],
           exponent.count == 1, case let .number(text) = exponent[0],
           text.utf8.allSatisfy({ (48...57).contains($0) }), let power = Int(text),
           (3...16).contains(power), text == String(power) {
            let sine = name == "sin"
            let function = sine ? "cos" : "sin"
            let outer = sine ? "cos" : "−sin"
            let expected: String
            if degrees {
                func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
                let common = gcd(power, 180)
                let fraction = "\(power / common)/\(180 / common)"
                expected = "(\(sine ? "" : "-")\(fraction))*x**\(power - 1)*pi*\(function)((1/180)*x**\(power)*pi)"
            } else {
                expected = "\(sine ? "" : "-")\(power)*x**\(power - 1)*\(function)(x**\(power))"
            }
            guard kernelResult == expected else { return nil }
            if degrees {
                return ["角度制先换算为弧度：u = πx^\(power)/180。",
                        "由幂法则，u′ = \(power)πx^\(power - 1)/180。",
                        "应用链式法则：\(name)(u)′ = \(outer)(u)·u′。",
                        "代入得到导数：\(outer)(πx^\(power)/180)·\(power)πx^\(power - 1)/180。"]
            }
            return ["令 u = x^\(power)，由幂法则得到 u′ = \(power)x^\(power - 1)。",
                    "应用链式法则：\(name)(u)′ = \(outer)(u)·u′。",
                    "代入得到导数：\(power)x^\(power - 1)·\(outer)(x^\(power))。"]
        }
        if case let .function(name, argument, _) = body[0],
           (name == "sin" || name == "cos"),
           argument == [.power([.variable("x")], [.number("2")])] {
            let sine = name == "sin"
            let function = sine ? "cos" : "sin"
            let expected = degrees
                ? "(\(sine ? "1" : "-1")/90)*x*pi*\(function)((1/180)*x**2*pi)"
                : "\(sine ? "" : "-")2*x*\(function)(x**2)"
            guard kernelResult == expected else { return nil }
            let outer = sine ? "cos" : "−sin"
            if degrees {
                return ["角度制先换算为弧度：u = πx²/180。",
                        "由幂法则，u′ = 2πx/180 = πx/90。",
                        "应用链式法则：\(name)(u)′ = \(outer)(u)·u′。",
                        "代入得到导数：\(outer)(πx²/180)·πx/90。"]
            }
            return ["令 u = x²，由幂法则得到 u′ = 2x。",
                    "应用链式法则：\(name)(u)′ = \(outer)(u)·u′。",
                    "代入得到导数：2x·\(outer)(x²)。"]
        }
        if case let .function(name, argument, _) = body[0],
           (name == "sin" || name == "cos"),
           argument == [.operatorSymbol("-"), .variable("x")] ||
           argument == [.operatorSymbol("-"), .number("1"), .variable("x")] ||
           argument == [.operatorSymbol("-"), .number("1"), .operatorSymbol("*"), .variable("x")] {
            let sine = name == "sin"
            let function = sine ? "cos" : "sin"
            let expected = degrees ? "(-1/180)*pi*\(function)((1/180)*x*pi)" : "-\(function)(x)"
            guard kernelResult == expected else { return nil }
            let outer = sine ? "cos" : "−sin"
            let parity = sine ? "余弦是偶函数：cos(−t) = cos(t)。" : "正弦是奇函数：sin(−t) = −sin(t)。"
            if degrees {
                return ["角度制先换算为弧度：u = −πx/180，u′ = −π/180。",
                        "应用链式法则：\(name)(u)′ = \(outer)(u)·u′。",
                        parity,
                        "化简得到导数：−π/180·\(function)(πx/180)。"]
            }
            return ["令 u = −x，则 u′ = −1。",
                    "应用链式法则：\(name)(u)′ = \(outer)(u)·u′。",
                    parity,
                    "化简得到导数：−\(function)(x)。"]
        }
        if case let .function(name, argument, _) = body[0],
           (name == "sin" || name == "cos"),
           argument.count == 3 || argument.count == 4,
           argument[0] == .operatorSymbol("-"),
           case let .number(text) = argument[1],
           ["2", "3", "4", "5", "6", "7", "8", "9"].contains(text),
           argument.last == .variable("x"),
           argument.count == 3 || argument[2] == .operatorSymbol("*"),
           let coefficient = Int(text) {
            let sine = name == "sin"
            let function = sine ? "cos" : "sin"
            let expected: String
            if degrees {
                func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
                let common = gcd(coefficient, 180)
                let fraction = "\(coefficient / common)/\(180 / common)"
                expected = "(-\(fraction))*pi*\(function)((\(fraction))*x*pi)"
            } else {
                expected = "-\(coefficient)*\(function)(\(coefficient)*x)"
            }
            guard kernelResult == expected else { return nil }
            let outer = sine ? "cos" : "−sin"
            let parity = sine ? "余弦是偶函数：cos(−t) = cos(t)。" : "正弦是奇函数：sin(−t) = −sin(t)。"
            if degrees {
                return ["角度制先换算为弧度：u = −\(coefficient)πx/180，u′ = −\(coefficient)π/180。",
                        "应用链式法则：\(name)(u)′ = \(outer)(u)·u′。",
                        parity,
                        "化简得到导数：−\(coefficient)π/180·\(function)(\(coefficient)πx/180)。"]
            }
            return ["令 u = −\(coefficient)x，则 u′ = −\(coefficient)。",
                    "应用链式法则：\(name)(u)′ = \(outer)(u)·u′。",
                    parity,
                    "化简得到导数：−\(coefficient)·\(function)(\(coefficient)x)。"]
        }
        if case let .function(name, argument, _) = body[0],
           (name == "sin" || name == "cos"),
           argument.count == 2 || argument.count == 3,
           case let .number(text) = argument[0],
           ["2", "3", "4", "5", "6", "7", "8", "9"].contains(text),
           argument.last == .variable("x"),
           argument.count == 2 || argument[1] == .operatorSymbol("*"),
           let coefficient = Int(text) {
            let sine = name == "sin"
            let outer = sine ? "cos" : "−sin"
            let expected: String
            if degrees {
                func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
                let common = gcd(coefficient, 180)
                let fraction = "\(coefficient / common)/\(180 / common)"
                let signed = sine ? fraction : "-" + fraction
                expected = "(\(signed))*pi*\(sine ? "cos" : "sin")((\(fraction))*x*pi)"
            } else {
                expected = "\(sine ? "" : "-")\(coefficient)*\(sine ? "cos" : "sin")(\(coefficient)*x)"
            }
            guard kernelResult == expected else { return nil }
            if degrees {
                return ["角度制先换算为弧度：u = \(coefficient)πx/180。",
                        "应用链式法则：\(name)(u)′ = \(outer)(u)·u′。",
                        "因为 u′ = \(coefficient)π/180，导数为 \(outer)(\(coefficient)πx/180)·\(coefficient)π/180。"]
            }
            return ["令 u = \(coefficient)x，则 u′ = \(coefficient)。",
                    "应用链式法则：(\(name) u)′ = \(outer)(u)·u′。",
                    "代入得到导数：\(coefficient)·\(outer)(\(coefficient)x)。"]
        }
        switch body[0] {
        case let .function("asinh", argument, _) where argument == [.variable("x")]:
            guard kernelResult == "(1 + x**2)**(-1/2)" else { return nil }
            return ["令 y = asinh(x)，则 x = sinh(y)，且 cosh(y) > 0。",
                    "对两边求导：1 = cosh(y)·y′，所以 y′ = 1/cosh(y)。",
                    "由 cosh²(y) − sinh²(y) = 1，得到 cosh(y) = √(1 + x²)。",
                    "因此导数为 1/√(1 + x²)，对所有实数 x 有定义。"]
        case let .function("atan", argument, _) where argument == [.variable("x")]:
            let expected = degrees ? "180/(pi*(1 + x**2))" : "(1 + x**2)**(-1)"
            guard kernelResult == expected else { return nil }
            if degrees {
                return ["弧度制下 (arctan x)′ = 1/(1 + x²)，对所有实数 x 有定义。",
                        "角度值等于弧度值乘以 180/π，求导时保留这一常数因子。",
                        "因此角度制导数为 180/[π(1 + x²)]。"]
            }
            return ["反正切求导公式：(arctan x)′ = 1/(1 + x²)。",
                    "因为 1 + x² > 0，导数对所有实数 x 有定义。"]
        case let .function(name, argument, _) where ["sinh", "cosh", "tanh"].contains(name) && argument == [.variable("x")]:
            switch name {
            case "sinh":
                guard kernelResult == "cosh(x)" else { return nil }
                return ["双曲正弦求导公式：(sinh x)′ = cosh x。", "因此导数为 cosh(x)。"]
            case "cosh":
                guard kernelResult == "sinh(x)" else { return nil }
                return ["双曲余弦求导公式：(cosh x)′ = sinh x。", "因此导数为 sinh(x)。"]
            default:
                guard kernelResult == "1 - tanh(x)**2" else { return nil }
                return ["双曲正切求导公式：(tanh x)′ = 1/cosh²(x)。",
                        "由双曲恒等式，1/cosh²(x) = 1 − tanh²(x)。",
                        "因此导数为 1 − tanh²(x)。"]
            }
        case .variable("x"):
            guard kernelResult == "1" else { return nil }
            return ["自变量对自身求导：dx/dx = 1。", "因此导数为 1。"]
        case .number, .variable("e"), .variable("pi"), .variable("π"):
            guard kernelResult == "0" else { return nil }
            return ["被求导的量不随 x 变化，是常数。", "常数的导数为 0。"]
        case let .power(base, exponent) where exponent == [.variable("x")] && base == [.variable("e")]:
            guard kernelResult == "exp(x)" else { return nil }
            return ["自然指数函数的求导公式：(eˣ)′ = eˣ。", "因此导数为 eˣ。"]
        case let .power(base, exponent) where exponent == [.variable("x")] && base == [.number("10")]:
            guard kernelResult == "10**x*log(10)" else { return nil }
            return ["正底数指数函数的求导公式：(aˣ)′ = aˣ·ln(a)。",
                    "代入 a = 10，导数为 10ˣ·ln(10)。"]
        case let .power(base, exponent) where exponent == [.variable("x")]:
            guard base.count == 1, case let .number(text) = base[0],
                  ["2", "3", "4", "5", "6", "7", "8", "9"].contains(text),
                  kernelResult == "\(text)**x*log(\(text))" else { return nil }
            return ["正底数指数函数的求导公式：(aˣ)′ = aˣ·ln(a)。",
                    "代入 a = \(text)，导数为 \(text)ˣ·ln(\(text))。"]
        case let .function(name, argument, _) where (name == "sin" || name == "cos") && argument == [.variable("x")]:
            let sine = name == "sin"
            if degrees {
                let expected = sine ? "(1/180)*pi*cos((1/180)*x*pi)" : "(-1/180)*pi*sin((1/180)*x*pi)"
                guard kernelResult == expected else { return nil }
                let outer = sine ? "cos" : "−sin"
                return ["角度制先换算为弧度：u = πx/180。",
                        "应用链式法则：\(name)(u)′ = \(outer)(u)·u′。",
                        "因为 u′ = π/180，导数为 \(outer)(πx/180)·π/180。"]
            }
            let expected = sine ? "cos(x)" : "-sin(x)"
            guard kernelResult == expected else { return nil }
            return ["弧度制下使用三角函数求导公式。",
                    sine ? "sin(x) 的导数为 cos(x)。" : "cos(x) 的导数为 −sin(x)。"]
        default: break
        }
        guard case let .power(base, exponent) = body[0],
              base == [.variable("x")], exponent.count == 1,
              case let .number(text) = exponent[0], !text.isEmpty,
              text.utf8.count <= 2, text.utf8.allSatisfy({ (48...57).contains($0) }),
              let power = Int(text), (1...16).contains(power) else { return nil }
        let expected = power == 1 ? "1" : power == 2 ? "2*x" : "\(power)*x**\(power - 1)"
        guard kernelResult == expected else { return nil }
        let final = power == 1 ? "1" : power == 2 ? "2x" : "\(power)x^(\(power - 1))"
        return ["使用幂函数求导公式：(xⁿ)′ = n·xⁿ⁻¹。",
                "代入 n = \(power)：(x^\(power))′ = \(power)·x^(\(power)−1)。",
                "化简得到：\(final)。"]
    }
}
