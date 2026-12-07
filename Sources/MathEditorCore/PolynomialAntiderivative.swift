/// Exact antiderivatives of bounded rational polynomials in x.
public enum PolynomialAntiderivative {
    private static func operand(_ text: String) -> FormulaNode {
        let negative = text.hasPrefix("-")
        let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
        let number: FormulaNode = parts.count == 1 ? .number(String(parts[0])) :
            .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), number] : [number], close: .real)
    }

    public static func integrate(_ snapshot: EditorSnapshot) throws -> String {
        let coefficients = try PolynomialIntegral.coefficients(for: snapshot)
        var terms: [String] = []
        for (index, coefficient) in coefficients.enumerated() where coefficient != "0" {
            try Task<Never, Never>.checkCancellation()
            let degree = index + 1
            let expression: [FormulaNode] = [operand(coefficient), .operatorSymbol("/"), .number(String(degree))]
            let integrated = try ExactCalculation.evaluate(EditorSnapshot(expression: expression, cursor: Cursor()))
            let negative = integrated.hasPrefix("-")
            let magnitude = negative ? String(integrated.dropFirst()) : integrated
            let variable = degree == 1 ? "x" : "x^\(degree)"
            let body = magnitude == "1" ? variable : "(\(magnitude))×\(variable)"
            if terms.isEmpty { terms.append((negative ? "-" : "") + body) }
            else { terms.append((negative ? " - " : " + ") + body) }
        }
        return (terms.isEmpty ? "0" : terms.joined()) + " + C"
    }
}
