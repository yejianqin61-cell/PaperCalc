/// A bounded single-variable rational-polynomial request for symbolic expansion.
public struct PolynomialExpansionRequest: Equatable, Sendable {
    public let expression: String

    public static func compile(_ snapshot: EditorSnapshot) throws -> Self {
        // The polynomial parser checks the complete structure, bounds its
        // depth and work, limits degree to 16, and rejects variable divisors.
        _ = try PolynomialIntegral.coefficients(for: snapshot)
        let wrapped = EditorSnapshot(expression: [.derivative(variable: "x", body: snapshot.expression)], cursor: Cursor())
        let expression = try SymbolicDerivativeRequest.compile(wrapped, degrees: false).expression
        return Self(expression: expression)
    }
}
