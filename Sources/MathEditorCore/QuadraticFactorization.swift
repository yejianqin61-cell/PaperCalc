/// Compatibility entry point for bounded rational quadratic factorization.
public enum QuadraticFactorization {
    public static func factor(_ snapshot: EditorSnapshot) throws -> String {
        let coefficients = try PolynomialIntegral.coefficients(for: snapshot)
        guard coefficients.count == 3, coefficients[2] != "0" else { throw ExactCalculation.Failure.unsupported }
        return try PolynomialFactorization.factor(snapshot)
    }
}
