/// Exact geometric distribution for the trial number of the first success.
public enum ExactGeometric {
    public enum Failure: Error, Equatable { case invalidTrials, invalidProbability }
    private static func operand(_ value: String) -> FormulaNode {
        let negative = value.hasPrefix("-")
        let parts = (negative ? String(value.dropFirst()) : value).split(separator: "/")
        let node: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), node] : [node], close: .real)
    }
    private static func calculate(_ a: String, _ operation: String, _ b: String) throws -> String {
        try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(a), .operatorSymbol(operation), operand(b)], cursor: Cursor()))
    }
    private static func validate(_ input: String) throws -> (String, String) {
        try Task<Never, Never>.checkCancellation()
        let p = try LinearSystemSolver.normalizedCoefficient(input)
        guard p != "0", !p.hasPrefix("-") else { throw Failure.invalidProbability }
        let q = try calculate("1", "-", p)
        guard !q.hasPrefix("-") else { throw Failure.invalidProbability }
        return (p, q)
    }
    private static func power(_ value: String, _ exponent: Int) throws -> String {
        var result = "1"
        for _ in 0..<exponent {
            try Task<Never, Never>.checkCancellation()
            result = try calculate(result, "*", value)
        }
        return result
    }
    public static func probability(trials: Int, probability input: String) throws -> String {
        guard (1...30).contains(trials) else { throw Failure.invalidTrials }
        let (p, q) = try validate(input)
        return try calculate(power(q, trials - 1), "*", p)
    }
    public static func cumulativeProbability(trials: Int, probability input: String) throws -> String {
        guard (1...30).contains(trials) else { throw Failure.invalidTrials }
        let (_, q) = try validate(input)
        return try calculate("1", "-", power(q, trials))
    }
    public static func atLeastProbability(trials: Int, probability input: String) throws -> String {
        guard (1...30).contains(trials) else { throw Failure.invalidTrials }
        let (_, q) = try validate(input)
        return try power(q, trials - 1)
    }
    public static func expectedValue(probability input: String) throws -> String {
        let (p, _) = try validate(input)
        return try calculate("1", "/", p)
    }
    public static func variance(probability input: String) throws -> String {
        let (p, q) = try validate(input)
        return try calculate(calculate(q, "/", p), "/", p)
    }
}
