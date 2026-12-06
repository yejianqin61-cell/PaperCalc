/// Exact binomial point probability with bounded work and rational arithmetic.
public enum ExactBinomial {
    public enum Failure: Error, Equatable { case invalidTrials, invalidSuccesses, invalidProbability }
    private static func operand(_ value: String) -> FormulaNode {
        let negative = value.hasPrefix("-")
        let parts = (negative ? String(value.dropFirst()) : value).split(separator: "/")
        let node: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), node] : [node], close: .real)
    }
    private static func calculate(_ a: String, _ operation: String, _ b: String) throws -> String {
        try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(a), .operatorSymbol(operation), operand(b)], cursor: Cursor()))
    }
    public static func probability(trials: Int, successes: Int, probability input: String) throws -> String {
        guard (0...30).contains(trials) else { throw Failure.invalidTrials }
        guard (0...trials).contains(successes) else { throw Failure.invalidSuccesses }
        let p = try LinearSystemSolver.normalizedCoefficient(input)
        guard !p.hasPrefix("-") else { throw Failure.invalidProbability }
        let q = try calculate("1", "-", p)
        guard !q.hasPrefix("-") else { throw Failure.invalidProbability }
        let expression: [FormulaNode] = [.number(String(trials)), .operatorSymbol("nCr"), .number(String(successes))]
        var value = try ExactCalculation.evaluate(EditorSnapshot(expression: expression, cursor: Cursor()))
        for _ in 0..<successes {
            try Task<Never, Never>.checkCancellation()
            value = try calculate(value, "*", p)
        }
        for _ in 0..<(trials - successes) {
            try Task<Never, Never>.checkCancellation()
            value = try calculate(value, "*", q)
        }
        return value
    }
}
