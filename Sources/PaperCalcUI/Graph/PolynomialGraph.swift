import Foundation
import MathEditorCore

/// A bounded polynomial compiled from the editor's exact expression semantics.
public struct PolynomialGraph: Equatable, Sendable {
    public let exactCoefficients: [String]
    private let coefficients: [Double]

    public init(snapshot: EditorSnapshot) throws {
        let exact = try PolynomialIntegral.coefficients(for: snapshot)
        let values = try exact.map { coefficient -> Double in
            let parts = coefficient.split(separator: "/", omittingEmptySubsequences: false)
            guard (1...2).contains(parts.count), let numerator = Double(parts[0]) else {
                throw ExactCalculation.Failure.unsupported
            }
            let denominator: Double
            if parts.count == 2 {
                guard let parsed = Double(parts[1]), parsed != 0 else { throw ExactCalculation.Failure.unsupported }
                denominator = parsed
            } else { denominator = 1 }
            let value = numerator / denominator
            guard value.isFinite else { throw ExactCalculation.Failure.outOfRange }
            return value
        }
        self.exactCoefficients = exact
        self.coefficients = values
    }

    /// Returns nil when the input or computed point cannot be represented finitely.
    public func value(at x: Double) -> Double? {
        guard x.isFinite else { return nil }
        var result = 0.0
        for coefficient in coefficients.reversed() {
            result = result * x + coefficient
            guard result.isFinite else { return nil }
        }
        return result
    }
}
