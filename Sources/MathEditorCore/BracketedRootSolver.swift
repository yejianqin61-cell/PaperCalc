import Foundation

/// Bounded bisection for a caller-provided real function on a specified interval.
/// A nonzero endpoint sign change does not establish continuity or exclude other roots.
public enum BracketedRootSolver {
    public enum Result: Equatable, Sendable {
        case root(value: Double, residual: Double)
        /// Reserved for a caller with an independent proof; bisection itself never returns this.
        case noRealRoots
        case notBracketed
        case nonFiniteValue
        case notConverged
        case invalidInput
    }

    /// Requires both interval width and residual tolerances unless an exact zero is found.
    /// Failure to bracket or converge is not evidence that no roots exist.
    public static func solve(lower: Double, upper: Double,
                             intervalTolerance: Double, residualTolerance: Double,
                             maxIterations: Int = 128,
                             function: (Double) -> Double) -> Result {
        guard lower.isFinite, upper.isFinite, lower < upper,
              intervalTolerance.isFinite, intervalTolerance > 0,
              residualTolerance.isFinite, residualTolerance > 0,
              (1...1024).contains(maxIterations) else { return .invalidInput }
        var left = lower, right = upper
        var leftValue = function(left)
        var rightValue = function(right)
        guard leftValue.isFinite, rightValue.isFinite else { return .nonFiniteValue }
        if leftValue == 0 { return .root(value: left, residual: 0) }
        if rightValue == 0 { return .root(value: right, residual: 0) }
        guard leftValue.sign != rightValue.sign else { return .notBracketed }

        for _ in 0..<maxIterations {
            let midpoint = left / 2 + right / 2
            guard midpoint > left, midpoint < right else {
                let useLeft = abs(leftValue) <= abs(rightValue)
                let residual = abs(useLeft ? leftValue : rightValue)
                guard right - left <= intervalTolerance, residual <= residualTolerance else { return .notConverged }
                return .root(value: useLeft ? left : right, residual: residual)
            }
            let value = function(midpoint)
            guard value.isFinite else { return .nonFiniteValue }
            if value == 0 { return .root(value: midpoint, residual: 0) }
            // Compute the half-width without overflowing for very large opposite endpoints.
            let halfWidth = right / 2 - left / 2
            if halfWidth <= intervalTolerance / 2 && abs(value) <= residualTolerance {
                return .root(value: midpoint, residual: abs(value))
            }
            if value.sign == leftValue.sign {
                left = midpoint
                leftValue = value
            } else {
                right = midpoint
                rightValue = value
            }
        }
        return .notConverged
    }
}
