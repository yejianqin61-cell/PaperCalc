/// Exact one-variable mean and variance for a bounded data set.
public enum ExactStatistics {
    public enum Failure: Error, Equatable { case invalidCount }
    public struct Result: Equatable, Sendable {
        public let count: Int
        public let mean: String
        public let populationVariance: String
        /// Undefined for a single observation.
        public let sampleVariance: String?
    }
    private static func operand(_ value: String) -> FormulaNode {
        let negative = value.hasPrefix("-")
        let parts = (negative ? String(value.dropFirst()) : value).split(separator: "/")
        let node: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), node] : [node], close: .real)
    }
    private static func calculate(_ a: String, _ op: String, _ b: String) throws -> String {
        try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(a), .operatorSymbol(op), operand(b)], cursor: Cursor()))
    }
    public static func summarize(_ inputs: [String]) throws -> Result {
        guard (1...100).contains(inputs.count) else { throw Failure.invalidCount }
        let values = try inputs.map(LinearSystemSolver.normalizedCoefficient)
        var total = "0"
        for value in values {
            try Task<Never, Never>.checkCancellation()
            total = try calculate(total, "+", value)
        }
        let mean = try calculate(total, "/", String(values.count))
        var squaredDeviations = "0"
        for value in values {
            try Task<Never, Never>.checkCancellation()
            let delta = try calculate(value, "-", mean)
            squaredDeviations = try calculate(squaredDeviations, "+", calculate(delta, "*", delta))
        }
        let population = try calculate(squaredDeviations, "/", String(values.count))
        let sample = values.count > 1 ? try calculate(squaredDeviations, "/", String(values.count - 1)) : nil
        return Result(count: values.count, mean: mean, populationVariance: population, sampleVariance: sample)
    }
}
