/// Exact identities over real x with the original logarithm domain retained.
public enum ExponentialLogIdentitySimplifier {
    private static func exponentSign(_ node: FormulaNode) -> Int? {
        guard case let .power(base, exponent) = node, base == [.variable("e")] else { return nil }
        if exponent == [.variable("x")] { return 1 }
        if exponent == [.operatorSymbol("-"), .variable("x")] { return -1 }
        return nil
    }
    private static func naturalLogArgument(_ node: FormulaNode) -> [FormulaNode]? {
        switch node {
        case let .function("ln", argument, close: .real): return argument
        case let .log(base: nil, argument: argument): return argument
        default: return nil
        }
    }
    private static func logOfExponent(_ node: FormulaNode) -> Int? {
        guard let argument = naturalLogArgument(node), argument.count == 1 else { return nil }
        return exponentSign(argument[0])
    }
    public static func simplify(_ snapshot: EditorSnapshot) throws -> String {
        try Task<Never, Never>.checkCancellation()
        try CalculusInputLimits.check(snapshot)
        let nodes = snapshot.expression
        if nodes.count == 1 {
            if case let .power(base, exponent) = nodes[0], base == [.variable("e")] {
                let logNode: FormulaNode?
                if exponent.count == 2, exponent[0] == .number("2") { logNode = exponent[1] }
                else if exponent.count == 3, exponent[0] == .number("2"), exponent[1] == .operatorSymbol("*") { logNode = exponent[2] }
                else { logNode = nil }
                if let logNode, naturalLogArgument(logNode) == [.variable("x")] {
                    try Task<Never, Never>.checkCancellation()
                    return "x^2；x > 0"
                }
            }
            if let sign = logOfExponent(nodes[0]) { return sign == 1 ? "x" : "-x" }
            if case let .power(base, exponent) = nodes[0], base == [.variable("e")], exponent.count == 1,
               let argument = naturalLogArgument(exponent[0]), argument.count == 1 {
                let degree: Int
                if argument[0] == .variable("x") { degree = 1 }
                else if case let .power(powerBase, powerExponent) = argument[0], powerBase == [.variable("x")],
                        powerExponent.count == 1, case let .number(text) = powerExponent[0],
                        !text.isEmpty, text.utf8.count <= 2, text.utf8.allSatisfy({ (48...57).contains($0) }),
                        let n = Int(text), (1...16).contains(n) { degree = n }
                else { throw ExactCalculation.Failure.unsupported }
                try Task<Never, Never>.checkCancellation()
                let result = degree == 1 ? "x" : "x^\(degree)"
                return degree.isMultiple(of: 2) ? "\(result)；x ≠ 0" : "\(result)；x > 0"
            }
        }
        if nodes.count == 3, nodes[1] == .operatorSymbol("+") {
            let x: [FormulaNode] = [.variable("x")]
            let reciprocal: [FormulaNode] = [.fraction([.number("1")], x)]
            if let first = naturalLogArgument(nodes[0]), let second = naturalLogArgument(nodes[2]) {
                if first == x && second == x { return "(2)×ln(x)；x > 0" }
                if (first == x && second == reciprocal) || (second == x && first == reciprocal) {
                    return "0；x > 0"
                }
            }
        }
        if (nodes.count == 4 || nodes.count == 5), nodes[1] == .operatorSymbol("-"),
           naturalLogArgument(nodes[0]) == [.power([.variable("x")], [.number("2")])],
           nodes[2] == .number("2") {
            let logNode = nodes.count == 4 ? nodes[3] : nodes[4]
            if (nodes.count == 4 || nodes[3] == .operatorSymbol("*")),
               naturalLogArgument(logNode) == [.variable("x")] { return "0；x > 0" }
        }
        if nodes.count == 3, nodes[1] == .operatorSymbol("+"),
           let first = logOfExponent(nodes[0]), let second = logOfExponent(nodes[2]), first == -second {
            return "0"
        }
        let factors: [FormulaNode]
        if nodes.count == 2 { factors = nodes }
        else if nodes.count == 3, nodes[1] == .operatorSymbol("*") { factors = [nodes[0], nodes[2]] }
        else { throw ExactCalculation.Failure.unsupported }
        if let first = exponentSign(factors[0]), let second = exponentSign(factors[1]), first == -second { return "1" }
        throw ExactCalculation.Failure.unsupported
    }
}
