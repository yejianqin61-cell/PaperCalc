/// Exact one-variable summary for a bounded data set.
public enum ExactStatistics {
    public enum Failure: Error, Equatable { case invalidCount, mismatchedCount }
    public struct Result: Equatable, Sendable {
        public let count: Int
        public let mean: String
        public let minimum: String
        public let maximum: String
        /// Maximum minus minimum; nil if the exact result exceeds the supported range.
        public let range: String?
        public let median: String
        public let populationVariance: String
        /// Undefined for a single observation or nil if outside the exact range.
        public let sampleVariance: String?
        /// nil means the exact root exceeds the supported radical range.
        public let populationStandardDeviation: String?
        /// nil means one observation, an out-of-range variance, or an unsupported exact root.
        public let sampleStandardDeviation: String?
    }
    public struct PairedResult: Equatable, Sendable {
        public let count: Int
        public let meanX: String
        public let meanY: String
        public let populationCovariance: String
        /// nil means one observation or the result exceeds the exact range.
        public let sampleCovariance: String?
        /// Least-squares y = slope*x + intercept; nil when x has no variation
        /// or the slope exceeds the exact arithmetic range.
        public let slope: String?
        public let intercept: String?
        /// True when the slope or intercept exceeds the exact arithmetic range.
        public let regressionOutOfRange: Bool
        /// R² is undefined when either variable has no variation.
        public let determination: String?
        /// True if R² could not be represented within the exact arithmetic range.
        public let determinationOutOfRange: Bool
        /// Signed Pearson correlation, when its exact root is supported.
        public let correlation: String?
        public let correlationOutOfRange: Bool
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
    private static func standardDeviation(_ variance: String) throws -> String? {
        try Task<Never, Never>.checkCancellation()
        do { return try ExactComplex.principalSquareRootText(ofReal: variance) }
        catch ExactCalculation.Failure.unsupported { return nil }
        catch ExactCalculation.Failure.outOfRange { return nil }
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
    private static func mean(_ values: [String]) throws -> String {
        try Task<Never, Never>.checkCancellation()
        if values.dropFirst().allSatisfy({ $0 == values[0] }) { return values[0] }
        do {
            var total = "0"
            for value in values {
                try Task<Never, Never>.checkCancellation()
                total = try calculate(total, "+", value)
            }
            return try calculate(total, "/", String(values.count))
        } catch ExactCalculation.Failure.outOfRange {
            do {
                let anchor = values[0]
                var offsets = "0"
                for value in values {
                    try Task<Never, Never>.checkCancellation()
                    offsets = try calculate(offsets, "+", calculate(value, "-", anchor))
                }
                return try calculate(anchor, "+", calculate(offsets, "/", String(values.count)))
            } catch ExactCalculation.Failure.outOfRange {
                var total = "0"
                let positive = values.filter { !$0.hasPrefix("-") }
                let negative = values.filter { $0.hasPrefix("-") }
                var p = 0, n = 0
                while p < positive.count || n < negative.count {
                    try Task<Never, Never>.checkCancellation()
                    let useNegative = n < negative.count && (p == positive.count || !total.hasPrefix("-") && total != "0")
                    let value: String
                    if useNegative { value = negative[n]; n += 1 }
                    else { value = positive[p]; p += 1 }
                    total = try calculate(total, "+", calculate(value, "/", String(values.count)))
                }
                return total
            }
        }
    }
    public static func summarize(_ inputs: [String]) throws -> Result {
        guard (1...100).contains(inputs.count) else { throw Failure.invalidCount }
        let values = try inputs.map(LinearSystemSolver.normalizedCoefficient)
        try Task<Never, Never>.checkCancellation()
        if values.dropFirst().allSatisfy({ $0 == values[0] }) {
            let value = values[0]
            let sample: String? = values.count > 1 ? "0" : nil
            return Result(count: values.count, mean: value, minimum: value, maximum: value, range: "0", median: value,
                          populationVariance: "0", sampleVariance: sample,
                          populationStandardDeviation: "0", sampleStandardDeviation: sample)
        }
        let mean = try mean(values)
        var population: String
        let sample: String?
        do {
            var squaredDeviations = "0"
            for value in values {
                try Task<Never, Never>.checkCancellation()
                let delta = try calculate(value, "-", mean)
                squaredDeviations = try calculate(squaredDeviations, "+", calculate(delta, "*", delta))
            }
            population = try calculate(squaredDeviations, "/", String(values.count))
            sample = values.count > 1 ? try calculate(squaredDeviations, "/", String(values.count - 1)) : nil
        } catch ExactCalculation.Failure.outOfRange {
            func variance(divisor: Int) throws -> String {
                var total = "0"
                for value in values {
                    try Task<Never, Never>.checkCancellation()
                    let delta = try calculate(value, "-", mean)
                    let contribution: String
                    do {
                        contribution = try calculate(calculate(delta, "*", delta), "/", String(divisor))
                    } catch ExactCalculation.Failure.outOfRange {
                        contribution = try calculate(calculate(delta, "/", String(divisor)), "*", delta)
                    }
                    total = try calculate(total, "+", contribution)
                }
                return total
            }
            population = try variance(divisor: values.count)
            if values.count > 1 {
                do { sample = try variance(divisor: values.count - 1) }
                catch ExactCalculation.Failure.outOfRange { sample = nil }
            } else { sample = nil }
        }
        let populationDeviation = try standardDeviation(population)
        let sampleDeviation = try sample.flatMap { try standardDeviation($0) }
        let ordered = try values.map(orderedValue).sorted { a, b in
            // Signed full-width products avoid overflow and preserve exact order.
            let left = a.numerator.multipliedFullWidth(by: b.denominator)
            let right = b.numerator.multipliedFullWidth(by: a.denominator)
            return left.high == right.high ? left.low < right.low : left.high < right.high
        }
        let middle = ordered.count / 2
        let median: String
        if ordered.count.isMultiple(of: 2) {
            let lower = ordered[middle - 1].text, upper = ordered[middle].text
            do { median = try calculate(calculate(lower, "+", upper), "/", "2") }
            catch ExactCalculation.Failure.outOfRange {
                median = try calculate(lower, "+", calculate(calculate(upper, "-", lower), "/", "2"))
            }
        } else { median = ordered[middle].text }
        let range: String?
        do { range = try calculate(ordered[ordered.count - 1].text, "-", ordered[0].text) }
        catch ExactCalculation.Failure.outOfRange { range = nil }
        return Result(count: values.count, mean: mean, minimum: ordered[0].text, maximum: ordered[ordered.count - 1].text, range: range,
                      median: median, populationVariance: population, sampleVariance: sample,
                      populationStandardDeviation: populationDeviation, sampleStandardDeviation: sampleDeviation)
    }
    public static func summarizePairs(x: [String], y: [String]) throws -> PairedResult {
        guard x.count == y.count else { throw Failure.mismatchedCount }
        guard (1...100).contains(x.count) else { throw Failure.invalidCount }
        let xs = try x.map(LinearSystemSolver.normalizedCoefficient)
        let ys = try y.map(LinearSystemSolver.normalizedCoefficient)
        let meanX = try mean(xs)
        let meanY = try mean(ys)
        if xs.dropFirst().allSatisfy({ $0 == xs[0] }) {
            try Task<Never, Never>.checkCancellation()
            return PairedResult(count: xs.count, meanX: meanX, meanY: meanY,
                                populationCovariance: "0", sampleCovariance: xs.count > 1 ? "0" : nil,
                                slope: nil, intercept: nil, regressionOutOfRange: false, determination: nil, determinationOutOfRange: false,
                                correlation: nil, correlationOutOfRange: false)
        }
        if ys.dropFirst().allSatisfy({ $0 == ys[0] }) {
            try Task<Never, Never>.checkCancellation()
            return PairedResult(count: xs.count, meanX: meanX, meanY: meanY,
                                populationCovariance: "0", sampleCovariance: xs.count > 1 ? "0" : nil,
                                slope: "0", intercept: meanY, regressionOutOfRange: false,
                                determination: nil, determinationOutOfRange: false,
                                correlation: nil, correlationOutOfRange: false)
        }
        func centeredSums(divisor: Int) throws -> (String, String, String?) {
            var sxx = "0", syy: String? = "0"
            var positiveXY: [String] = [], negativeXY: [String] = [], orderedXY: [String] = []
            func contribution(_ a: String, _ b: String) throws -> String {
                do { return try calculate(calculate(a, "*", b), "/", String(divisor)) }
                catch ExactCalculation.Failure.outOfRange {
                    return try calculate(calculate(a, "/", String(divisor)), "*", b)
                }
            }
            for (a, b) in zip(xs, ys) {
                try Task<Never, Never>.checkCancellation()
                let dx = try calculate(a, "-", meanX), dy = try calculate(b, "-", meanY)
                sxx = try calculate(sxx, "+", contribution(dx, dx))
                let xy = try contribution(dx, dy)
                orderedXY.append(xy)
                if xy.hasPrefix("-") { negativeXY.append(xy) } else { positiveXY.append(xy) }
                if let current = syy {
                    do { syy = try calculate(current, "+", contribution(dy, dy)) }
                    catch ExactCalculation.Failure.outOfRange { syy = nil }
                }
            }
            // Opposite signed contributions can cancel even when the input
            // order would make a representable final sum overflow midway.
            var sxy = "0"
            do {
                var positiveIndex = 0, negativeIndex = 0
                while positiveIndex < positiveXY.count || negativeIndex < negativeXY.count {
                    try Task<Never, Never>.checkCancellation()
                    let useNegative = negativeIndex < negativeXY.count &&
                        (positiveIndex == positiveXY.count || (!sxy.hasPrefix("-") && sxy != "0"))
                    let next: String
                    if useNegative { next = negativeXY[negativeIndex]; negativeIndex += 1 }
                    else { next = positiveXY[positiveIndex]; positiveIndex += 1 }
                    sxy = try calculate(sxy, "+", next)
                }
            } catch ExactCalculation.Failure.outOfRange {
                sxy = "0"
                for next in orderedXY {
                    try Task<Never, Never>.checkCancellation()
                    sxy = try calculate(sxy, "+", next)
                }
            }
            return (sxx, sxy, syy)
        }
        let sxx: String, sxy: String, syy: String?
        let normalized: Bool
        do { (sxx, sxy, syy) = try centeredSums(divisor: 1); normalized = false }
        catch ExactCalculation.Failure.outOfRange {
            (sxx, sxy, syy) = try centeredSums(divisor: xs.count)
            normalized = true
        }
        var correlationSums: (String, String, String?)?
        if !normalized, syy == nil, sxy != "0" {
            do {
                let scaled = try centeredSums(divisor: xs.count)
                if scaled.2 != nil { correlationSums = scaled }
            } catch ExactCalculation.Failure.outOfRange {
                // Retain the original covariance and regression when scaling
                // introduces its own unrepresentable intermediate value.
            }
        }
        let population = normalized ? sxy : try calculate(sxy, "/", String(xs.count))
        let sample: String?
        if xs.count > 1 {
            if normalized {
                do {
                    do { sample = try calculate(calculate(sxy, "/", String(xs.count - 1)), "*", String(xs.count)) }
                    catch ExactCalculation.Failure.outOfRange {
                        sample = try calculate(calculate(sxy, "*", String(xs.count)), "/", String(xs.count - 1))
                    }
                } catch ExactCalculation.Failure.outOfRange { sample = nil }
            } else { sample = try calculate(sxy, "/", String(xs.count - 1)) }
        } else { sample = nil }
        var slope: String?, intercept: String?
        var regressionOutOfRange = false
        if sxx != "0" {
            do { slope = try calculate(sxy, "/", sxx) }
            catch ExactCalculation.Failure.outOfRange { regressionOutOfRange = true }
            if let slope {
                do { intercept = try calculate(meanY, "-", calculate(slope, "*", meanX)) }
                catch ExactCalculation.Failure.outOfRange { regressionOutOfRange = true }
            }
        }
        var determination: String?
        var determinationOutOfRange = false
        let (correlationXX, correlationXY, correlationYY) = correlationSums ?? (sxx, sxy, syy)
        if correlationXX != "0" {
            if let correlationYY {
                if correlationYY != "0" {
                    do { determination = try calculate(calculate(correlationXY, "/", correlationXX), "*", calculate(correlationXY, "/", correlationYY)) }
                    catch ExactCalculation.Failure.outOfRange { determinationOutOfRange = true }
                }
            } else if sxy == "0" {
                // Overflow of the nonnegative sum proves y varies. Zero covariance
                // therefore determines both R² and correlation without that sum.
                determination = "0"
            } else { determinationOutOfRange = true }
        }
        var correlation: String?
        var correlationOutOfRange = determinationOutOfRange
        if let determination {
            if let magnitude = try standardDeviation(determination) {
                correlation = sxy.hasPrefix("-") && magnitude != "0" ? "-" + magnitude : magnitude
            } else { correlationOutOfRange = true }
        }
        return PairedResult(count: xs.count, meanX: meanX, meanY: meanY, populationCovariance: population,
                            sampleCovariance: sample, slope: slope, intercept: intercept, regressionOutOfRange: regressionOutOfRange, determination: determination,
                            determinationOutOfRange: determinationOutOfRange, correlation: correlation,
                            correlationOutOfRange: correlationOutOfRange)
    }
}
