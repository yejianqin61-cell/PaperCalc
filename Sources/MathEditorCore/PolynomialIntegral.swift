/// Exact definite integration for bounded rational polynomials in x.
public enum PolynomialIntegral {
    private typealias Polynomial = [String]

    private static func operand(_ text: String) -> FormulaNode {
        let negative = text.hasPrefix("-")
        let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
        let value: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), value] : [value], close: .real)
    }

    private static func calculate(_ a: String, _ op: String, _ b: String) throws -> String {
        try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(a), .operatorSymbol(op), operand(b)], cursor: Cursor()))
    }

    private static func normalized(_ coefficients: Polynomial) -> Polynomial {
        var result = coefficients
        while result.count > 1 && result.last == "0" { result.removeLast() }
        return result
    }

    private static func add(_ a: Polynomial, _ b: Polynomial, subtract: Bool = false) throws -> Polynomial {
        try (0..<max(a.count, b.count)).map { index in
            try calculate(index < a.count ? a[index] : "0", subtract ? "-" : "+", index < b.count ? b[index] : "0")
        }
    }

    private static func multiply(_ a: Polynomial, _ b: Polynomial) throws -> Polynomial {
        guard a.count + b.count - 2 <= 16 else { throw ExactCalculation.Failure.outOfRange }
        var result = Array(repeating: "0", count: a.count + b.count - 1)
        for i in a.indices {
            try Task<Never, Never>.checkCancellation()
            for j in b.indices {
                result[i + j] = try calculate(result[i + j], "+", calculate(a[i], "*", b[j]))
            }
        }
        return result
    }

    private struct Parser {
        let nodes: [FormulaNode]
        let depth: Int
        var position = 0
        var next: FormulaNode? { nodes.indices.contains(position) ? nodes[position] : nil }

        mutating func sum() throws -> Polynomial {
            var result = try product()
            while next == .operatorSymbol("+") || next == .operatorSymbol("-") {
                let subtract = next == .operatorSymbol("-")
                position += 1
                result = try add(result, product(), subtract: subtract)
            }
            return result
        }

        mutating func product() throws -> Polynomial {
            var result = try term()
            while let node = next {
                if node == .operatorSymbol("*") || node == .operatorSymbol("/") {
                    let divide = node == .operatorSymbol("/")
                    position += 1
                    let right = try term()
                    if divide {
                        let divisor = normalized(right)
                        guard divisor.count == 1 else { throw ExactCalculation.Failure.unsupported }
                        result = try result.map { try calculate($0, "/", divisor[0]) }
                    } else { result = try multiply(result, right) }
                } else {
                    switch node {
                    case .number, .variable, .paren, .fraction, .power:
                        result = try multiply(result, term())
                    default: return result
                    }
                }
            }
            return result
        }

        mutating func term() throws -> Polynomial {
            try Task<Never, Never>.checkCancellation()
            var negative = false
            while next == .operatorSymbol("+") || next == .operatorSymbol("-") {
                if next == .operatorSymbol("-") { negative.toggle() }
                position += 1
            }
            guard let node = next else { throw ExactCalculation.Failure.incomplete }
            position += 1
            let value: Polynomial
            switch node {
            case .variable("x"): value = ["0", "1"]
            case .number:
                value = [try ExactCalculation.evaluate(EditorSnapshot(expression: [node], cursor: Cursor()))]
            case let .paren(content, _): value = try parse(content, depth: depth + 1)
            case let .fraction(top, bottom):
                let numerator = try parse(top, depth: depth + 1)
                let denominator = normalized(try parse(bottom, depth: depth + 1))
                guard denominator.count == 1 else { throw ExactCalculation.Failure.unsupported }
                value = try numerator.map { try calculate($0, "/", denominator[0]) }
            case let .power(base, exponent):
                guard exponent.count == 1, case let .number(text) = exponent[0],
                      let count = Int(text), (0...16).contains(count) else { throw ExactCalculation.Failure.unsupported }
                let factor = try parse(base, depth: depth + 1)
                var power: Polynomial = ["1"]
                for _ in 0..<count { power = try multiply(power, factor) }
                value = power
            default: throw ExactCalculation.Failure.unsupported
            }
            return negative ? try value.map { try calculate("0", "-", $0) } : value
        }
    }

    private static func parse(_ nodes: [FormulaNode], depth: Int = 0) throws -> Polynomial {
        guard depth < 32, nodes.count <= 512 else { throw ExactCalculation.Failure.outOfRange }
        var parser = Parser(nodes: nodes, depth: depth)
        let result = try parser.sum()
        guard parser.position == nodes.count else { throw ExactCalculation.Failure.unsupported }
        return result
    }

    /// Exact coefficients in ascending degree order for a bounded polynomial in x.
    public static func coefficients(for snapshot: EditorSnapshot) throws -> [String] {
        try CalculusInputLimits.check(snapshot)
        return try parse(snapshot.expression)
    }

    /// Canonical degree after the entire original expression has been validated.
    static func normalizedCoefficients(for snapshot: EditorSnapshot) throws -> [String] {
        normalized(try coefficients(for: snapshot))
    }

    public static func evaluate(_ snapshot: EditorSnapshot) throws -> String {
        try CalculusInputLimits.check(snapshot)
        guard snapshot.expression.count == 1,
              case let .integral(lower, upper, body, variable) = snapshot.expression[0], variable == "x" else {
            throw ExactCalculation.Failure.unsupported
        }
        let a = try ExactCalculation.evaluate(EditorSnapshot(expression: lower, cursor: Cursor()))
        let b = try ExactCalculation.evaluate(EditorSnapshot(expression: upper, cursor: Cursor()))
        var coefficients = try parse(body)
        while coefficients.count > 1 && coefficients.last == "0" { coefficients.removeLast() }
        // Validate the integrand first, then avoid unnecessary powers when the
        // bounds coincide; those powers can overflow even though the result is zero.
        if a == b { return "0" }
        if coefficients == ["0"] { return "0" }
        // An odd polynomial integrates to zero on symmetric bounds, without
        // evaluating potentially enormous endpoint powers.
        let isOdd = coefficients.enumerated().allSatisfy { index, coefficient in
            !index.isMultiple(of: 2) || coefficient == "0"
        }
        if isOdd, (try? calculate("0", "-", a)) == b { return "0" }
        var result = "0", aPower = "1", bPower = "1"
        for (degree, coefficient) in coefficients.enumerated() {
            try Task<Never, Never>.checkCancellation()
            aPower = try calculate(aPower, "*", a)
            bPower = try calculate(bPower, "*", b)
            let contribution: String
            do {
                let difference = try calculate(bPower, "-", aPower)
                contribution = try calculate(calculate(coefficient, "*", difference), "/", String(degree + 1))
            } catch ExactCalculation.Failure.outOfRange {
                let factor = try calculate(coefficient, "/", String(degree + 1))
                let upper = try calculate(factor, "*", bPower)
                let lower = try calculate(factor, "*", aPower)
                contribution = try calculate(upper, "-", lower)
            }
            result = try calculate(result, "+", contribution)
        }
        return result
    }
}
