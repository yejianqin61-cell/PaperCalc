import Foundation

/// Bounded approximate integral of e^(a*x+b) for rational a and b.
public enum NumericExponentialIntegral {
    private static func coefficients(_ snapshot: EditorSnapshot) throws -> (Double, Double) {
        try CalculusInputLimits.check(snapshot)
        guard snapshot.expression.count == 1,
              case let .integral(_, _, body, variable) = snapshot.expression[0], variable == "x",
              body.count == 1, case let .power(base, exponent) = body[0],
              base == [.variable("e")], exponent.count <= 16 else { throw ExactCalculation.Failure.unsupported }
        let terms = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: exponent, cursor: Cursor()))
        guard terms.count <= 2 else { throw ExactCalculation.Failure.unsupported }
        let offset = try asDouble(terms[0])
        let slope = terms.count == 2 ? try asDouble(terms[1]) : 0
        guard abs(slope) <= 16, abs(offset) <= 100 else { throw ExactCalculation.Failure.outOfRange }
        return (slope, offset)
    }
    private static func asDouble(_ exact: String) throws -> Double {
        let parts = exact.split(separator: "/")
        guard (1...2).contains(parts.count), let numerator = Double(parts[0]),
              let denominator = parts.count == 2 ? Double(parts[1]) : 1.0, denominator != 0 else { throw ExactCalculation.Failure.outOfRange }
        let result = numerator / denominator
        guard result.isFinite else { throw ExactCalculation.Failure.outOfRange }
        return result
    }
    public static func supports(_ snapshot: EditorSnapshot) -> Bool { (try? coefficients(snapshot)) != nil }

    /// Cheap routing check; `evaluate` performs all validation off the caller's thread.
    public static func isCandidate(_ snapshot: EditorSnapshot) -> Bool {
        guard snapshot.expression.count == 1,
              case let .integral(_, _, body, variable) = snapshot.expression[0], variable == "x",
              body.count == 1, case let .power(base, exponent) = body[0],
              base == [.variable("e")], exponent.count <= 16 else { return false }
        return true
    }

    public static func evaluate(_ snapshot: EditorSnapshot) throws -> String {
        try Task<Never, Never>.checkCancellation()
        let (slope, offset) = try coefficients(snapshot)
        guard case let .integral(lower, upper, _, _) = snapshot.expression[0] else { throw ExactCalculation.Failure.unsupported }
        let a = try asDouble(ExactCalculation.evaluate(EditorSnapshot(expression: lower, cursor: Cursor())))
        let b = try asDouble(ExactCalculation.evaluate(EditorSnapshot(expression: upper, cursor: Cursor())))
        guard abs(a) <= 10_000, abs(b) <= 10_000 else { throw ExactCalculation.Failure.outOfRange }
        let widthNodes: [FormulaNode] = [.paren(upper, close: .real), .operatorSymbol("-"), .paren(lower, close: .real)]
        let width = try asDouble(ExactCalculation.evaluate(EditorSnapshot(expression: widthNodes, cursor: Cursor())))
        guard abs(width) <= 1_000 else { throw ExactCalculation.Failure.outOfRange }
        if width == 0 { return "0" }
        guard a != b, abs(width) >= max(a.ulp, b.ulp) * 128 else { throw ExactCalculation.Failure.outOfRange }
        let first = offset.addingProduct(a, slope)
        let delta = width * slope
        let last = first + delta
        guard first.isFinite, last.isFinite, (-700...700).contains(first), (-700...700).contains(last) else { throw ExactCalculation.Failure.outOfRange }
        let value: Double
        if slope == 0 { value = width * exp(offset) }
        else if delta > 0 { value = exp(last) * (-expm1(-delta)) / slope }
        else { value = exp(first) * expm1(delta) / slope }
        try Task<Never, Never>.checkCancellation()
        guard value.isFinite, value != 0 else { throw ExactCalculation.Failure.outOfRange }
        return String(format: "%.15g", locale: Locale(identifier: "en_US_POSIX"), value)
    }
}
