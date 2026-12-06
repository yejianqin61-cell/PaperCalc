/// Exact one-variable summary for a bounded data set.
public enum ExactStatistics {
    public enum Failure: Error, Equatable { case invalidCount }
    public struct Result: Equatable, Sendable {
        public let count: Int
        public let mean: String
        public let minimum: String
        public let maximum: String
        public let median: String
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
    private struct OrderedValue {
        let text: String
        let numerator: Int64
        let denominator: Int64
    }
    private static func orderedValue(_ text: String) throws -> OrderedValue {
        let parts = text.split(separator: "/", omittingEmptySubsequences: false)
        guard (1...2).contains(parts.count), let numerator = Int64(parts[0]),
              let denominator = parts.count == 2 ? Int64(parts[1]) : 1, denominator > 0 else {
            throw ExactCalculation.Failure.outOfRange
        }
        return OrderedValue(text: text, numerator: numerator, denominator: denominator)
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
        let ordered = try values.map(orderedValue).sorted { a, b in
            // Signed full-width products avoid overflow and preserve exact order.
            let left = a.numerator.multipliedFullWidth(by: b.denominator)
            let right = b.numerator.multipliedFullWidth(by: a.denominator)
            return left.high == right.high ? left.low < right.low : left.high < right.high
        }
        let middle = ordered.count / 2
        let median = ordered.count.isMultiple(of: 2)
            ? try calculate(calculate(ordered[middle - 1].text, "+", ordered[middle].text), "/", "2")
            : ordered[middle].text
        return Result(count: values.count, mean: mean, minimum: ordered[0].text, maximum: ordered[ordered.count - 1].text,
                      median: median, populationVariance: population, sampleVariance: sample)
    }
}
