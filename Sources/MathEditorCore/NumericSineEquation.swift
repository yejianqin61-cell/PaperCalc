import Foundation

/// A continuous sine or cosine of a bounded linear expression equals another linear expression.
public struct NumericTrigonometricEquation: Sendable {
    public enum Function: String, Sendable { case sine = "sin", cosine = "cos" }
    public let function: Function
    public let constant: String
    public let degrees: Bool
    public let slope: String
    public let offset: String
    public let targetSlope: String
    private let target: Double
    private let numericTargetSlope: Double
    private let numericSlope: Double
    private let numericOffset: Double

    public var argumentDescription: String {
        slope == "1" && offset == "0" ? "x" : "(\(slope))x + (\(offset))"
    }
    public var targetDescription: String {
        targetSlope == "0" ? constant : "(\(targetSlope))x + (\(constant))"
    }

    /// Compare the exact rational before converting it to floating point.
    private var constantOutsideRange: Bool {
        guard targetSlope == "0" else { return false }
        let parts = constant.split(separator: "/")
        guard let numerator = Int64(parts[0]), let denominator = parts.count == 2 ? Int64(parts[1]) : 1 else { return true }
        return numerator.magnitude > denominator.magnitude
    }

    private func signedResidual(at x: Double) -> Double? {
        guard !constantOutsideRange, x.isFinite, abs(x) <= 1_000_000 else { return nil }
        let argument = numericSlope * x + numericOffset
        guard argument.isFinite, abs(argument) <= 1_000_000 else { return nil }
        let angle = degrees ? argument * (.pi / 180) : argument
        let linear = numericTargetSlope * x + target
        guard linear.isFinite, abs(linear) <= 1_000_000 else { return nil }
        let value = (function == .sine ? sin(angle) : cos(angle)) - linear
        return value.isFinite ? value : nil
    }

    /// Conservative rounding-risk estimate for the two affine expressions.
    private func roundingRisk(atMagnitude magnitude: Double) -> Double {
        let scale = abs(numericSlope) * magnitude + abs(numericOffset)
            + abs(numericTargetSlope) * magnitude + abs(target) + 1
        return 8 * Double.ulpOfOne * scale
    }

    /// Floating-point residual, unavailable when affine rounding risk is too large.
    public func residual(at x: Double, tolerance: Double = 1e-10) -> Double? {
        guard tolerance.isFinite, tolerance > 0, roundingRisk(atMagnitude: abs(x)) <= tolerance / 4 else { return nil }
        return signedResidual(at: x).map { abs($0) }
    }

    public static func compile(_ snapshot: EditorSnapshot, degrees: Bool) throws -> Self {
        let equals = snapshot.expression.indices.filter { snapshot.expression[$0] == .operatorSymbol("=") }
        guard equals.count == 1, let index = equals.first else { throw ExactCalculation.Failure.unsupported }
        let left = Array(snapshot.expression[..<index]), right = Array(snapshot.expression.dropFirst(index + 1))
        func argumentClosed(_ nodes: [FormulaNode], depth: Int = 0) -> Bool {
            guard depth < 32 else { return false }
            return nodes.allSatisfy { node in
                switch node {
                case .number, .operatorSymbol: return true
                case let .variable(name): return name == "x"
                case let .paren(body, close): return close == .real && argumentClosed(body, depth: depth + 1)
                case let .fraction(a, b), let .power(a, b): return argumentClosed(a, depth: depth + 1) && argumentClosed(b, depth: depth + 1)
                default: return false
                }
            }
        }
        func trigonometricFunction(_ nodes: [FormulaNode]) -> (Function, [String])? {
            guard nodes.count == 1, case let .function(name, argument, close) = nodes[0],
                  close == .real, argumentClosed(argument), let function = Function(rawValue: name),
                  let coefficients = try? PolynomialIntegral.coefficients(for: EditorSnapshot(expression: argument, cursor: Cursor())),
                  coefficients.count >= 2, coefficients[1] != "0", coefficients.dropFirst(2).allSatisfy({ $0 == "0" }) else { return nil }
            return (function, coefficients)
        }
        let constantNodes: [FormulaNode]
        let function: Function
        let coefficients: [String]
        if let found = trigonometricFunction(left) { (function, coefficients) = found; constantNodes = right }
        else if let found = trigonometricFunction(right) { (function, coefficients) = found; constantNodes = left }
        else { throw ExactCalculation.Failure.unsupported }
        guard argumentClosed(constantNodes) else { throw ExactCalculation.Failure.unsupported }
        let targetCoefficients = try PolynomialIntegral.coefficients(for: EditorSnapshot(expression: constantNodes, cursor: Cursor()))
        guard !targetCoefficients.isEmpty, targetCoefficients.dropFirst(2).allSatisfy({ $0 == "0" }) else { throw ExactCalculation.Failure.unsupported }
        let constant = targetCoefficients[0], targetSlope = targetCoefficients.count > 1 ? targetCoefficients[1] : "0"
        func numeric(_ value: String) throws -> Double {
            let parts = value.split(separator: "/")
            guard let numerator = Double(parts[0]), let denominator = parts.count == 2 ? Double(parts[1]) : 1 else { throw ExactCalculation.Failure.outOfRange }
            let result = numerator / denominator
            guard result.isFinite else { throw ExactCalculation.Failure.outOfRange }
            return result
        }
        return try Self(function: function, constant: constant, degrees: degrees, slope: coefficients[1], offset: coefficients[0], targetSlope: targetSlope,
                        target: numeric(constant), numericTargetSlope: numeric(targetSlope), numericSlope: numeric(coefficients[1]), numericOffset: numeric(coefficients[0]))
    }

    /// Searches only the specified interval; callers must not interpret failure as no real solutions.
    public func solve(lower: Double, upper: Double, intervalTolerance: Double = 1e-10,
                      residualTolerance: Double = 1e-10) -> BracketedRootSolver.Result {
        let first = numericSlope * lower + numericOffset, last = numericSlope * upper + numericOffset
        let firstTarget = numericTargetSlope * lower + target, lastTarget = numericTargetSlope * upper + target
        guard lower.isFinite, upper.isFinite, lower < upper, intervalTolerance.isFinite, intervalTolerance > 0,
              residualTolerance.isFinite, residualTolerance > 0, abs(lower) <= 1_000_000, abs(upper) <= 1_000_000,
              first.isFinite, last.isFinite, abs(first) <= 1_000_000, abs(last) <= 1_000_000,
              firstTarget.isFinite, lastTarget.isFinite, abs(firstTarget) <= 1_000_000, abs(lastTarget) <= 1_000_000 else { return .invalidInput }
        if constantOutsideRange { return .notBracketed }
        // Large terms can cancel after conversion to Double and fabricate an exact zero.
        // Fail closed if a conservative rounding estimate consumes too much tolerance.
        guard roundingRisk(atMagnitude: max(abs(lower), abs(upper))) <= residualTolerance / 4 else { return .notConverged }
        func bisect(_ a: Double, _ b: Double) -> BracketedRootSolver.Result {
            BracketedRootSolver.solve(lower: a, upper: b, intervalTolerance: intervalTolerance,
                                      residualTolerance: residualTolerance) { x in
                self.signedResidual(at: x) ?? .nan
            }
        }
        let direct = bisect(lower, upper)
        guard direct == .notBracketed else { return direct }
        // Fixed sampling can discover an interior sign change but cannot prove completeness.
        guard var previousValue = signedResidual(at: lower) else { return .nonFiniteValue }
        var previous = lower
        for index in 1...128 {
            let point = index == 128 ? upper : lower + (upper - lower) * (Double(index) / 128)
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

/// Compatibility wrapper for callers that require a sine equation specifically.
public struct NumericSineEquation: Sendable {
    private let equation: NumericTrigonometricEquation
    public var trigonometricEquation: NumericTrigonometricEquation { equation }
    public var constant: String { equation.constant }
    public var degrees: Bool { equation.degrees }
    public static func compile(_ snapshot: EditorSnapshot, degrees: Bool) throws -> Self {
        let equation = try NumericTrigonometricEquation.compile(snapshot, degrees: degrees)
        guard equation.function == .sine, equation.slope == "1", equation.offset == "0", equation.targetSlope == "0" else { throw ExactCalculation.Failure.unsupported }
        return Self(equation: equation)
    }
    public func solve(lower: Double, upper: Double, intervalTolerance: Double = 1e-10,
                      residualTolerance: Double = 1e-10) -> BracketedRootSolver.Result {
        equation.solve(lower: lower, upper: upper, intervalTolerance: intervalTolerance, residualTolerance: residualTolerance)
    }
}
