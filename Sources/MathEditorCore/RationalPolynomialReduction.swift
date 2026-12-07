/// Reduces bounded rational polynomials while retaining the original domain.
public enum RationalPolynomialReduction {
    public struct Result: Equatable, Sendable {
        public let expression: String
        public let originalDenominator: String
        public var display: String { "\(expression)；(\(originalDenominator)) ≠ 0" }
    }
    private static func operand(_ text: String) -> FormulaNode {
        let negative = text.hasPrefix("-")
        let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
        let value: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), value] : [value], close: .real)
    }
    private static func calculate(_ a: String, _ op: String, _ b: String) throws -> String {
        try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(a), .operatorSymbol(op), operand(b)], cursor: Cursor()))
    }
    private static func normalize(_ polynomial: [String]) -> [String] {
        var values = polynomial
        while values.count > 1 && values.last == "0" { values.removeLast() }
        return values
    }
    private static func divide(_ dividend: [String], _ divisor: [String]) throws -> (quotient: [String], remainder: [String]) {
        var remainder = normalize(dividend)
        let divisor = normalize(divisor)
        guard divisor != ["0"] else { throw ExactCalculation.Failure.divisionByZero }
        var quotient = Array(repeating: "0", count: max(1, remainder.count - divisor.count + 1))
        while remainder != ["0"] && remainder.count >= divisor.count {
            try Task<Never, Never>.checkCancellation()
            let degree = remainder.count - divisor.count
            let factor = try calculate(remainder.last!, "/", divisor.last!)
            quotient[degree] = factor
            for index in divisor.indices {
                remainder[index + degree] = try calculate(remainder[index + degree], "-", calculate(factor, "*", divisor[index]))
            }
            remainder = normalize(remainder)
        }
        return (normalize(quotient), remainder)
    }
    private static func format(_ polynomial: [String]) -> String {
        var output = ""
        for index in polynomial.indices.reversed() where polynomial[index] != "0" {
            let negative = polynomial[index].hasPrefix("-")
            let magnitude = negative ? String(polynomial[index].dropFirst()) : polynomial[index]
            let variable = index == 0 ? "" : index == 1 ? "x" : "x^\(index)"
            let term = index == 0 ? magnitude : magnitude == "1" ? variable : "(\(magnitude))×\(variable)"
            output += output.isEmpty ? (negative ? "-" : "") + term : (negative ? " - " : " + ") + term
        }
        return output.isEmpty ? "0" : output
    }
    public static func reduce(_ snapshot: EditorSnapshot) throws -> Result {
        try Task<Never, Never>.checkCancellation()
        try CalculusInputLimits.check(snapshot)
        let top: [FormulaNode], bottom: [FormulaNode]
        if snapshot.expression.count == 1, case let .fraction(a, b) = snapshot.expression[0] {
            top = a; bottom = b
        } else if snapshot.expression.count == 3, snapshot.expression[1] == .operatorSymbol("/"),
                  case let .paren(a, _) = snapshot.expression[0], case let .paren(b, _) = snapshot.expression[2] {
            top = a; bottom = b
        } else { throw ExactCalculation.Failure.unsupported }
        let numerator = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: top, cursor: Cursor()))
        let denominator = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: bottom, cursor: Cursor()))
        guard (3...17).contains(denominator.count), numerator.count <= 17 else { throw ExactCalculation.Failure.unsupported }
        if numerator == ["0"] { return Result(expression: "0", originalDenominator: format(denominator)) }
        var a = numerator, b = denominator
        while b != ["0"] {
            try Task<Never, Never>.checkCancellation()
            let remainder = try divide(a, b).remainder
            a = b; b = remainder
        }
        guard a.count > 1 else { throw ExactCalculation.Failure.unsupported }
        let lead = a.last!
        let gcd = try a.map { try calculate($0, "/", lead) }
        let n = try divide(numerator, gcd), d = try divide(denominator, gcd)
        guard n.remainder == ["0"], d.remainder == ["0"] else { throw ExactCalculation.Failure.undefined }
        // Normalize the remaining denominator to monic form, including its
        // constant factor, while preserving the original denominator below.
        let scale = d.quotient.last!
        let reducedNumerator = try n.quotient.map { try calculate($0, "/", scale) }
        let reducedDenominator = try d.quotient.map { try calculate($0, "/", scale) }
        let numeratorText = format(reducedNumerator), denominatorText = format(reducedDenominator)
        let result = reducedDenominator == ["1"] ? numeratorText : "(\(numeratorText))/(\(denominatorText))"
        return Result(expression: result, originalDenominator: format(denominator))
    }
}
