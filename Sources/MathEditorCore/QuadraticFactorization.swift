/// Exact factorization of rational quadratics with an integer root in -16...16.
public enum QuadraticFactorization {
    private static func operand(_ text: String) -> FormulaNode {
        let negative = text.hasPrefix("-")
        let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
        let value: FormulaNode = parts.count == 1 ? .number(String(parts[0])) :
            .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), value] : [value], close: .real)
    }

    private static func calculate(_ left: String, _ operation: String, _ right: String) throws -> String {
        try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(left), .operatorSymbol(operation), operand(right)], cursor: Cursor()))
    }

    public static func factor(_ snapshot: EditorSnapshot) throws -> String {
        let coefficients = try PolynomialIntegral.coefficients(for: snapshot)
        guard coefficients.count == 3, coefficients[2] != "0" else { throw ExactCalculation.Failure.unsupported }
        let a = coefficients[2], b = coefficients[1], c = coefficients[0]
        for root in [0] + (1...16).flatMap({ [$0, -$0] }) {
            try Task<Never, Never>.checkCancellation()
            let r = String(root)
            let quotientConstant = try calculate(b, "+", calculate(a, "*", r))
            let remainder = try calculate(c, "+", calculate(quotientConstant, "*", r))
            if remainder == "0" {
                let first = root == 0 ? "x" : root > 0 ? "x - \(root)" : "x + \(-root)"
                return "(\(first))×((\(a))×x + (\(quotientConstant)))"
            }
        }
        throw ExactCalculation.Failure.unsupported
    }
}
