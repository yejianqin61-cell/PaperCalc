/// Factors bounded polynomials using rational roots or a restricted quartic identity.
public enum PolynomialFactorization {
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
        var coefficients = try PolynomialIntegral.coefficients(for: snapshot)
        while coefficients.count > 1 && coefficients.last == "0" { coefficients.removeLast() }
        guard (3...17).contains(coefficients.count), coefficients.last != "0" else { throw ExactCalculation.Failure.unsupported }
        let degree = coefficients.count - 1
        // x⁴ + 4k⁴ = (x² − 2kx + 2k²)(x² + 2kx + 2k²).
        // Use a small integer bound to keep candidate arithmetic exact and predictable.
        if degree == 4, coefficients[4] == "1", coefficients[1...3].allSatisfy({ $0 == "0" }),
           let constant = Int(coefficients[0]), constant > 0 {
            for k in 1...16 {
                try Task<Never, Never>.checkCancellation()
                if constant == 4 * k * k * k * k {
                    let linear = 2 * k, constantTerm = 2 * k * k
                    return "(x^2 - (\(linear))×x + \(constantTerm))×(x^2 + (\(linear))×x + \(constantTerm))"
                }
            }
        }
        func gcd(_ a: Int, _ b: Int) -> Int {
            var a = a, b = b
            while b != 0 { (a, b) = (b, a % b) }
            return a
        }
        let integers = ([0] + (1...16).flatMap({ [$0, -$0] })).map { ($0, 1) }
        let fractions = (2...8).flatMap { denominator in
            (1...16).filter { gcd($0, denominator) == 1 }.flatMap { [($0, denominator), (-$0, denominator)] }
        }
        var skippedOutOfRangeCandidate = false
        for (numerator, denominator) in integers + fractions {
            try Task<Never, Never>.checkCancellation()
            let magnitude = denominator == 1 ? String(abs(numerator)) : "\(abs(numerator))/\(denominator)"
            let r = (numerator < 0 ? "-" : "") + magnitude
            var quotient = Array(repeating: "0", count: degree)
            quotient[degree - 1] = coefficients[degree]
            let remainder: String
            do {
                for index in stride(from: degree - 1, through: 1, by: -1) {
                    try Task<Never, Never>.checkCancellation()
                    quotient[index - 1] = try calculate(coefficients[index], "+", calculate(quotient[index], "*", r))
                }
                remainder = try calculate(coefficients[0], "+", calculate(quotient[0], "*", r))
            } catch ExactCalculation.Failure.outOfRange {
                skippedOutOfRangeCandidate = true
                continue
            }
            if remainder == "0" {
                let displayed = denominator == 1 ? magnitude : "(\(magnitude))"
                let first = numerator == 0 ? "x" : numerator > 0 ? "x - \(displayed)" : "x + \(displayed)"
                if degree > 2 {
                    var quotientNodes: [FormulaNode] = []
                    for (power, value) in quotient.enumerated() {
                        if !quotientNodes.isEmpty { quotientNodes.append(.operatorSymbol("+")) }
                        quotientNodes.append(operand(value))
                        if power > 0 {
                            quotientNodes.append(.operatorSymbol("*"))
                            quotientNodes.append(power == 1 ? .variable("x") : .power([.variable("x")], [.number(String(power))]))
                        }
                    }
                    do {
                        let remaining = try factor(EditorSnapshot(expression: quotientNodes, cursor: Cursor()))
                        return "(\(first))×\(remaining)"
                    } catch ExactCalculation.Failure.unsupported {
                        // Keep the exact factorization already established.
                    } catch ExactCalculation.Failure.outOfRange {
                        // A candidate exceeded the arithmetic bound; retain the valid partial result.
                    }
                }
                let terms = stride(from: degree - 1, through: 1, by: -1).compactMap { power -> String? in
                    guard quotient[power] != "0" else { return nil }
                    return "(\(quotient[power]))×x" + (power == 1 ? "" : "^\(power)")
                } + ["(\(quotient[0]))"]
                return "(\(first))×(\(terms.joined(separator: " + ")))"
            }
        }
        throw skippedOutOfRangeCandidate ? ExactCalculation.Failure.outOfRange : ExactCalculation.Failure.unsupported
    }
}
