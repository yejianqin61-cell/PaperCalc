/// Exact trigonometric identities for bounded, everywhere-defined linear arguments.
public enum TrigonometricIdentitySimplifier {
    private static func argument(_ node: FormulaNode, name: String, squared: Bool) -> [FormulaNode]? {
        let function: FormulaNode
        if squared {
            guard case let .power(base, exponent) = node, base.count == 1, exponent == [.number("2")] else { return nil }
            function = base[0]
        } else { function = node }
        guard case let .function(actual, body, close: .real) = function, actual == name,
              body.count <= 32, body.filter({ $0 == .variable("x") }).count == 1,
              body.allSatisfy({ node in
                  switch node {
                  case .number, .variable("x"): return true
                  case let .operatorSymbol(op): return ["+", "-", "*"].contains(op)
                  default: return false
                  }
              }) else { return nil }
        return body
    }
    private static func coefficients(_ nodes: [FormulaNode]) throws -> [String] {
        let value = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: nodes, cursor: Cursor()))
        guard value.count == 2, value[1] != "0" else { throw ExactCalculation.Failure.unsupported }
        return value
    }
    private static func twice(_ value: String) throws -> String {
        let negative = value.hasPrefix("-")
        let parts = (negative ? String(value.dropFirst()) : value).split(separator: "/")
        let node: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        let operand = FormulaNode.paren(negative ? [.operatorSymbol("-"), node] : [node], close: .real)
        return try ExactCalculation.evaluate(EditorSnapshot(expression: [operand, .operatorSymbol("*"), .number("2")], cursor: Cursor()))
    }
    public static func simplify(_ snapshot: EditorSnapshot) throws -> String {
        try Task<Never, Never>.checkCancellation()
        try CalculusInputLimits.check(snapshot)
        let nodes = snapshot.expression
        if nodes.count == 3, nodes[1] == .operatorSymbol("+") {
            for (first, second) in [(nodes[0], nodes[2]), (nodes[2], nodes[0])] {
                if first == .number("1"), let tangent = argument(second, name: "tan", squared: true) {
                    let value = RationalPolynomialReduction.format(try coefficients(tangent))
                    try Task<Never, Never>.checkCancellation()
                    return "1/(cos(\(value))^2)；cos(\(value)) ≠ 0"
                }
                if let sine = argument(first, name: "sin", squared: true),
                   let cosine = argument(second, name: "cos", squared: true), sine == cosine {
                    _ = try coefficients(sine)
                    try Task<Never, Never>.checkCancellation()
                    return "1"
                }
            }
        }
        if nodes.count == 3 {
            if nodes[1] == .operatorSymbol("-"),
               case let .power(sineBase, sineExponent) = nodes[0], sineBase.count == 1, sineExponent == [.number("4")],
               case let .power(cosineBase, cosineExponent) = nodes[2], cosineBase.count == 1, cosineExponent == [.number("4")],
               let sine = argument(sineBase[0], name: "sin", squared: false),
               let cosine = argument(cosineBase[0], name: "cos", squared: false), sine == cosine {
                let doubled = try coefficients(sine).map(twice)
                try Task<Never, Never>.checkCancellation()
                return "-cos(\(RationalPolynomialReduction.format(doubled)))"
            }
            if nodes[1] == .operatorSymbol("*") {
                for (first, second) in [(nodes[0], nodes[2]), (nodes[2], nodes[0])] {
                    if let tangent = argument(first, name: "tan", squared: false),
                       let cosine = argument(second, name: "cos", squared: false), tangent == cosine {
                        let value = RationalPolynomialReduction.format(try coefficients(tangent))
                        try Task<Never, Never>.checkCancellation()
                        return "sin(\(value))；cos(\(value)) ≠ 0"
                    }
                    if let sine = argument(first, name: "sin", squared: false),
                       let cosine = argument(second, name: "cos", squared: false), sine == cosine {
                        let doubled = try coefficients(sine).map(twice)
                        try Task<Never, Never>.checkCancellation()
                        return "(1/2)×sin(\(RationalPolynomialReduction.format(doubled)))"
                    }
                }
            }
            if nodes[1] == .operatorSymbol("-"),
               let cosine = argument(nodes[0], name: "cos", squared: true),
               let sine = argument(nodes[2], name: "sin", squared: true), cosine == sine {
                let doubled = try coefficients(sine).map(twice)
                try Task<Never, Never>.checkCancellation()
                return "cos(\(RationalPolynomialReduction.format(doubled)))"
            }
        }
        if nodes.count == 1, case let .fraction(numerator, denominator) = nodes[0],
           numerator.count == 1, let doubledArgument = argument(numerator[0], name: "sin", squared: false) {
            let sine: FormulaNode?
            if denominator.count == 2, denominator[0] == .number("2") { sine = denominator[1] }
            else if denominator.count == 3, denominator[0] == .number("2"), denominator[1] == .operatorSymbol("*") { sine = denominator[2] }
            else { sine = nil }
            if let sine, let originalArgument = argument(sine, name: "sin", squared: false) {
                let originalCoefficients = try coefficients(originalArgument)
                if try coefficients(doubledArgument) == originalCoefficients.map(twice) {
                    let value = RationalPolynomialReduction.format(originalCoefficients)
                    try Task<Never, Never>.checkCancellation()
                    return "cos(\(value))；sin(\(value)) ≠ 0"
                }
            }
        }
        func doubleAngle(_ cosine: FormulaNode, _ tail: [FormulaNode]) throws -> Bool {
            guard let cosArgument = argument(cosine, name: "cos", squared: false) else { return false }
            let sineNode: FormulaNode
            if tail.count == 2, tail[0] == .number("2") { sineNode = tail[1] }
            else if tail.count == 3, tail[0] == .number("2"), tail[1] == .operatorSymbol("*") { sineNode = tail[2] }
            else { return false }
            guard let sinArgument = argument(sineNode, name: "sin", squared: true) else { return false }
            let cosineCoefficients = try coefficients(cosArgument), sineCoefficients = try coefficients(sinArgument)
            return try cosineCoefficients == sineCoefficients.map(twice)
        }
        if (nodes.count == 4 || nodes.count == 5), nodes[1] == .operatorSymbol("+"),
           try doubleAngle(nodes[0], Array(nodes.dropFirst(2))) {
            try Task<Never, Never>.checkCancellation()
            return "1"
        }
        throw ExactCalculation.Failure.unsupported
    }
}
