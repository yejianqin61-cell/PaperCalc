/// Compatibility entry point for bounded rational quadratic factorization.
public enum QuadraticFactorization {
    public static func factor(_ snapshot: EditorSnapshot) throws -> String {
        var coefficients = try PolynomialIntegral.coefficients(for: snapshot)
        while coefficients.count > 1 && coefficients.last == "0" { coefficients.removeLast() }
        guard coefficients.count == 3, coefficients[2] != "0" else { throw ExactCalculation.Failure.unsupported }
        return try PolynomialFactorization.factor(snapshot)
    }
}
