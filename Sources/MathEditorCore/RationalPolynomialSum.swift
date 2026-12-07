/// Combines two bounded linear-denominator rational expressions.
public enum RationalPolynomialSum {
    public static func combine(_ snapshot: EditorSnapshot) throws -> String {
        try Task<Never, Never>.checkCancellation()
        try CalculusInputLimits.check(snapshot)
        let nodes = snapshot.expression
        guard nodes.count == 3, case let .fraction(a, b) = nodes[0],
              case let .operatorSymbol(operation) = nodes[1], operation == "+" || operation == "-",
              case let .fraction(c, d) = nodes[2] else { throw ExactCalculation.Failure.unsupported }
        func coefficients(_ nodes: [FormulaNode]) throws -> [String] {
            try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: nodes, cursor: Cursor()))
        }
        let aCoefficients = try coefficients(a), bCoefficients = try coefficients(b)
        let cCoefficients = try coefficients(c), dCoefficients = try coefficients(d)
        guard aCoefficients.count <= 2, cCoefficients.count <= 2,
              bCoefficients.count == 2, dCoefficients.count == 2 else { throw ExactCalculation.Failure.unsupported }
        func group(_ value: [FormulaNode]) -> FormulaNode { .paren(value, close: .real) }
        let top: [FormulaNode] = [group(a), .operatorSymbol("*"), group(d), .operatorSymbol(operation), group(c), .operatorSymbol("*"), group(b)]
        let bottom: [FormulaNode] = [group(b), .operatorSymbol("*"), group(d)]
        let combined = EditorSnapshot(expression: [.fraction(top, bottom)], cursor: Cursor())
        // A common factor may cancel; the reducer keeps the original product
        // of denominators as a nonzero condition.
        do { return try RationalPolynomialReduction.reduce(combined).display }
        catch ExactCalculation.Failure.unsupported {
            let numerator = try coefficients(top), denominator = try coefficients(bottom)
            guard denominator.count == 3 else { throw ExactCalculation.Failure.unsupported }
            let numeratorText = RationalPolynomialReduction.format(numerator)
            let denominatorText = RationalPolynomialReduction.format(denominator)
            return "(\(numeratorText))/(\(denominatorText))；(\(denominatorText)) ≠ 0"
        }
    }
}
