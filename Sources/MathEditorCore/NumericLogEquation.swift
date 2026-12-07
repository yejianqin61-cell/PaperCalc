import Foundation

/// A bounded logarithmic equation with a nonzero rational slope.
public struct NumericLogEquation: Sendable {
    public enum Base: String, Sendable { case natural = "ln", common = "log₁₀", integer = "log", reciprocal = "log_reciprocal" }
    public let base: Base
    /// The integer base, or the denominator when the base is reciprocal.
    public let integerBase: Int?
    public var baseDescription: String {
        guard let value = integerBase else { return base.rawValue }
        return base == .reciprocal ? "log_(1/\(value))" : "log_\(value)"
    }
    public let slope: String
    public let offset: String
    public let targetSlope: String
    public let constant: String
    private let a: Double
    private let b: Double
    private let c: Double
    private let d: Double
    private let logarithmDivisor: Double

    private var amplification: Double { integerBase != nil ? max(1, 1 / abs(logarithmDivisor)) : 1 }
    private func baseRoundingRisk(_ argument: Double) -> Double {
        guard integerBase != nil else { return 0 }
        guard argument > 0, argument.isFinite else { return .infinity }
        return 8 * Double.ulpOfOne * (abs(log(argument) / logarithmDivisor) + 1)
    }

    public static func compile(_ snapshot: EditorSnapshot) throws -> Self {
        let indices = snapshot.expression.indices.filter { snapshot.expression[$0] == .operatorSymbol("=") }
        guard indices.count == 1, let index = indices.first else { throw ExactCalculation.Failure.unsupported }
        var left = Array(snapshot.expression[..<index]), right = Array(snapshot.expression.dropFirst(index + 1))
        // Reuse the existing exact linear-expression parser, preserving the original close state.
        func substitute(_ nodes: inout [FormulaNode]) -> (Base, Int?)? {
            guard nodes.count == 1 else { return nil }
            switch nodes[0] {
            case let .function(name, argument, close) where name == "ln":
                nodes[0] = .function("sin", argument, close: close)
                return (.natural, nil)
            case let .function(name, argument, close) where name == "log":
                nodes[0] = .function("sin", argument, close: close)
                return (.common, nil)
            case let .log(base: nil, argument: argument):
                nodes[0] = .function("sin", argument, close: .real)
                return (.natural, nil)
            case let .log(base: base?, argument: argument):
                guard base.count == 1 else { return nil }
                let text: String
                let reciprocal: Bool
                switch base[0] {
                case let .number(number): text = number; reciprocal = false
                case let .fraction(numerator, denominator):
                    guard numerator == [.number("1")], denominator.count == 1,
                          case let .number(number) = denominator[0] else { return nil }
                    text = number; reciprocal = true
                default: return nil
                }
                guard !text.isEmpty, text.utf8.allSatisfy({ (48...57).contains($0) }),
                      let value = Int(text), (2...1000).contains(value) else { return nil }
                nodes[0] = .function("sin", argument, close: .real)
                if reciprocal { return (.reciprocal, value) }
                return value == 10 ? (.common, nil) : (.integer, value)
            default: return nil
            }
        }
        let base: Base
        let integerBase: Int?
        if let found = substitute(&left) { (base, integerBase) = found }
        else if let found = substitute(&right) { (base, integerBase) = found }
        else { throw ExactCalculation.Failure.unsupported }
        let temporary = EditorSnapshot(expression: left + [.operatorSymbol("=")] + right, cursor: Cursor())
        let linear = try NumericTrigonometricEquation.compile(temporary, degrees: false)
        func number(_ value: String) throws -> Double {
            let parts = value.split(separator: "/")
            guard let numerator = Double(parts[0]), let denominator = parts.count == 2 ? Double(parts[1]) : 1,
                  denominator != 0 else { throw ExactCalculation.Failure.outOfRange }
            let result = numerator / denominator
            guard result.isFinite else { throw ExactCalculation.Failure.outOfRange }
            return result
        }
        return try Self(base: base, integerBase: integerBase, slope: linear.slope, offset: linear.offset, targetSlope: linear.targetSlope, constant: linear.constant,
                        a: number(linear.slope), b: number(linear.offset), c: number(linear.targetSlope), d: number(linear.constant),
                        logarithmDivisor: integerBase.map { (base == .reciprocal ? -1 : 1) * log(Double($0)) } ?? 1)
    }

    private func signedResidual(at x: Double) -> Double? {
        let argument = a * x + b, rhs = c * x + d
        guard x.isFinite, abs(x) <= 1_000_000, argument.isFinite, argument > 0, argument <= 1_000_000,
              rhs.isFinite, abs(rhs) <= 1_000_000 else { return nil }
        let value: Double
        switch base {
        case .natural: value = log(argument) - rhs
        case .common: value = log10(argument) - rhs
        case .integer, .reciprocal: value = log(argument) / logarithmDivisor - rhs
        }
        return value.isFinite ? value : nil
    }

    /// Prove a zero argument at a bounded dyadic endpoint without relying on Double cancellation.
    private func hasExactZeroArgument(at x: Double) -> Bool {
        guard x.isFinite, abs(x) <= 1_000_000 else { return false }
        var endpoint: String?
        for power in 0...20 {
            let denominator = Int64(1) << power
            let scaled = x * Double(denominator)
            if scaled.rounded(.towardZero) == scaled {
                endpoint = "\(Int64(scaled))/\(denominator)"
                break
            }
        }
        guard let endpoint else { return false }
        return hasExactZeroArgument(endpoint: endpoint)
    }

    /// Prove the boundary from a bounded exact endpoint supplied by the caller.
    public func isExactDomainBoundary(endpoint text: String) -> Bool {
        guard let endpoint = exactEndpoint(text) else { return false }
        return hasExactZeroArgument(endpoint: endpoint)
    }

    /// Prove that an exact endpoint is outside the positive logarithm domain.
    public func isExactDomainViolation(endpoint text: String) -> Bool {
        guard let endpoint = exactEndpoint(text),
              let value = exactArgument(endpoint: endpoint) else { return false }
        return value == "0" || value.hasPrefix("-")
    }

    /// Expand bounded scientific notation before the existing exact rational parser.
    private func exactEndpoint(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let result = try? LinearSystemSolver.normalizedCoefficient(trimmed) { return result }
        let unsignedPlus = trimmed.hasPrefix("+") ? String(trimmed.dropFirst()) : trimmed
        guard !(trimmed.hasPrefix("+") && unsignedPlus.hasPrefix("-")) else { return nil }
        guard unsignedPlus.lowercased().contains("e"), let literal = ApproximateLiteral(unsignedPlus),
              (-128...128).contains(literal.exponent) else { return nil }
        let parts = literal.mantissa.split(separator: ".", omittingEmptySubsequences: false)
        let digits = parts.joined()
        let position = parts[0].count + literal.exponent
        let magnitude: String
        if position <= 0 { magnitude = "0." + String(repeating: "0", count: -position) + digits }
        else if position >= digits.count { magnitude = digits + String(repeating: "0", count: position - digits.count) }
        else {
            let index = digits.index(digits.startIndex, offsetBy: position)
            magnitude = String(digits[..<index]) + "." + String(digits[index...])
        }
        guard magnitude.utf8.count <= 128 else { return nil }
        return try? LinearSystemSolver.normalizedCoefficient((literal.negative ? "-" : "") + magnitude)
    }

    private func hasExactZeroArgument(endpoint: String) -> Bool {
        exactArgument(endpoint: endpoint) == "0"
    }

    private func exactArgument(endpoint: String) -> String? {
        func operand(_ value: String) -> FormulaNode {
            let negative = value.hasPrefix("-")
            let parts = (negative ? String(value.dropFirst()) : value).split(separator: "/")
            let node: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
            return .paren(negative ? [.operatorSymbol("-"), node] : [node], close: .real)
        }
        let nodes: [FormulaNode] = [operand(slope), .operatorSymbol("*"), operand(endpoint), .operatorSymbol("+"), operand(offset)]
        return try? ExactCalculation.evaluate(EditorSnapshot(expression: nodes, cursor: Cursor()))
    }

    /// Check a displayed candidate with the same conservative affine error estimate.
    public func residual(at x: Double, tolerance: Double = 1e-10) -> Double? {
        guard x.isFinite, tolerance.isFinite, tolerance > 0 else { return nil }
        let argument = a * x + b
        let argumentRisk = 8 * Double.ulpOfOne * (abs(a) * abs(x) + abs(b) + 1)
        let rhsRisk = 8 * Double.ulpOfOne * (abs(c) * abs(x) + abs(d) + 1)
        guard argument > argumentRisk,
              argumentRisk / argument * amplification + rhsRisk + baseRoundingRisk(argument) <= tolerance / 4 else { return nil }
        return signedResidual(at: x).map { abs($0) }
    }

    /// A bounded search; a missing bracket does not prove there is no solution.
    public func solve(lower: Double, upper: Double, intervalTolerance: Double = 1e-10,
                      residualTolerance: Double = 1e-10) -> BracketedRootSolver.Result {
        guard lower.isFinite, upper.isFinite, lower < upper, abs(lower) <= 1_000_000, abs(upper) <= 1_000_000,
              intervalTolerance.isFinite, intervalTolerance > 0, residualTolerance.isFinite, residualTolerance > 0 else { return .invalidInput }
        let first = a * lower + b, last = a * upper + b
        let firstRHS = c * lower + d, lastRHS = c * upper + d
        guard first.isFinite, last.isFinite, firstRHS.isFinite, lastRHS.isFinite,
              max(first, last) <= 1_000_000, abs(firstRHS) <= 1_000_000, abs(lastRHS) <= 1_000_000 else { return .invalidInput }
        let magnitude = max(abs(lower), abs(upper))
        let argumentRisk = 8 * Double.ulpOfOne * (abs(a) * magnitude + abs(b) + 1)
        let minimum = min(first, last)
        if hasExactZeroArgument(at: lower) || hasExactZeroArgument(at: upper) { return .nonFiniteValue }
        if minimum < -argumentRisk { return .nonFiniteValue }
        guard minimum > argumentRisk else { return .notConverged }
        let rhsRisk = 8 * Double.ulpOfOne * (abs(c) * magnitude + abs(d) + 1)
        let baseRisk = max(baseRoundingRisk(first), baseRoundingRisk(last))
        guard argumentRisk / minimum * amplification + rhsRisk + baseRisk <= residualTolerance / 4 else { return .notConverged }
        func bisect(_ x: Double, _ y: Double) -> BracketedRootSolver.Result {
            BracketedRootSolver.solve(lower: x, upper: y, intervalTolerance: intervalTolerance, residualTolerance: residualTolerance) {
                self.signedResidual(at: $0) ?? .nan
            }
        }
        let direct = bisect(lower, upper)
        guard direct == .notBracketed else { return direct }
        guard var previousValue = signedResidual(at: lower) else { return .nonFiniteValue }
        var previous = lower
        for i in 1...128 {
            let point = i == 128 ? upper : lower + (upper - lower) * Double(i) / 128
            guard point > previous else { continue }
            guard let value = signedResidual(at: point) else { return .nonFiniteValue }
            if value == 0 { return .root(value: point, residual: 0) }
            if value.sign != previousValue.sign { return bisect(previous, point) }
            previous = point
            previousValue = value
        }
        return .notBracketed
    }
}
