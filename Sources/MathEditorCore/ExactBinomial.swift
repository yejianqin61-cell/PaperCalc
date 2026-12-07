/// Exact binomial probabilities with bounded work and rational arithmetic.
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
    private static func validate(trials: Int, successes: Int, probability input: String) throws -> (String, String) {
        try Task<Never, Never>.checkCancellation()
        guard (0...30).contains(trials) else { throw Failure.invalidTrials }
        guard (0...trials).contains(successes) else { throw Failure.invalidSuccesses }
        let p = try LinearSystemSolver.normalizedCoefficient(input)
        guard !p.hasPrefix("-") else { throw Failure.invalidProbability }
        let q = try calculate("1", "-", p)
        guard !q.hasPrefix("-") else { throw Failure.invalidProbability }
        return (p, q)
    }
    public static func probability(trials: Int, successes: Int, probability input: String) throws -> String {
        let (p, q) = try validate(trials: trials, successes: successes, probability: input)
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
    /// Expected number of successes, n*p.
    public static func expectedValue(trials: Int, probability input: String) throws -> String {
        let (p, _) = try validate(trials: trials, successes: 0, probability: input)
        return try calculate(String(trials), "*", p)
    }
    /// Variance of the number of successes, n*p*(1-p).
    public static func variance(trials: Int, probability input: String) throws -> String {
        let (p, q) = try validate(trials: trials, successes: 0, probability: input)
        return try calculate(calculate(String(trials), "*", p), "*", q)
    }
    /// Probability of at most `successes`, using adjacent-term recurrence.
    public static func cumulativeProbability(trials: Int, successes: Int, probability input: String) throws -> String {
        let (p, q) = try validate(trials: trials, successes: successes, probability: input)
        if successes == trials || p == "0" { return "1" }
        if q == "0" { return "0" }
        var term = "1"
        for _ in 0..<trials {
            try Task<Never, Never>.checkCancellation()
            term = try calculate(term, "*", q)
        }
        var total = term
        if successes > 0 {
            for k in 0..<successes {
                try Task<Never, Never>.checkCancellation()
                term = try calculate(calculate(calculate(calculate(term, "*", String(trials - k)), "/", String(k + 1)), "*", p), "/", q)
                total = try calculate(total, "+", term)
            }
        }
        return total
    }
    /// Probability of at least `successes`, expressed via the failure count.
    public static func atLeastProbability(trials: Int, successes: Int, probability input: String) throws -> String {
        let (_, failureProbability) = try validate(trials: trials, successes: successes, probability: input)
        return try cumulativeProbability(trials: trials, successes: trials - successes, probability: failureProbability)
    }
}
