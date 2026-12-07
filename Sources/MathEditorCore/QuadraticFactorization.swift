/// Exact factorization of rational quadratics with a bounded rational root.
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
        func gcd(_ a: Int, _ b: Int) -> Int {
            var a = a, b = b
            while b != 0 { (a, b) = (b, a % b) }
            return a
        }
        let integers = ([0] + (1...16).flatMap({ [$0, -$0] })).map { ($0, 1) }
        let fractions = (2...8).flatMap { denominator in
            (1...16).filter { gcd($0, denominator) == 1 }.flatMap { [($0, denominator), (-$0, denominator)] }
        }
        for (numerator, denominator) in integers + fractions {
            try Task<Never, Never>.checkCancellation()
            let magnitude = denominator == 1 ? String(abs(numerator)) : "\(abs(numerator))/\(denominator)"
            let r = (numerator < 0 ? "-" : "") + magnitude
            let quotientConstant = try calculate(b, "+", calculate(a, "*", r))
            let remainder = try calculate(c, "+", calculate(quotientConstant, "*", r))
            if remainder == "0" {
                let displayed = denominator == 1 ? magnitude : "(\(magnitude))"
                let first = numerator == 0 ? "x" : numerator > 0 ? "x - \(displayed)" : "x + \(displayed)"
                return "(\(first))×((\(a))×x + (\(quotientConstant)))"
            }
        }
        throw ExactCalculation.Failure.unsupported
    }
}
