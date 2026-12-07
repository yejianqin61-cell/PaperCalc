/// Exact finite-point limits of bounded rational polynomials in x.
public enum PolynomialFiniteLimit {
    private static func operand(_ text: String) -> FormulaNode {
        let negative = text.hasPrefix("-")
        let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
        let number: FormulaNode = parts.count == 1 ? .number(String(parts[0])) :
            .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), number] : [number], close: .real)
    }

    /// A polynomial is continuous everywhere, so its limit is its exact value.
    public static func evaluate(_ snapshot: EditorSnapshot, approaching input: String) throws -> String {
        let point = try LinearSystemSolver.normalizedCoefficient(input)
        let coefficients = try PolynomialIntegral.coefficients(for: snapshot)
        var result = "0"
        for coefficient in coefficients.reversed() {
            try Task<Never, Never>.checkCancellation()
            let expression: [FormulaNode] = [operand(result), .operatorSymbol("*"), operand(point),
                                             .operatorSymbol("+"), operand(coefficient)]
            result = try ExactCalculation.evaluate(EditorSnapshot(expression: expression, cursor: Cursor()))
        }
        return result
    }
}
