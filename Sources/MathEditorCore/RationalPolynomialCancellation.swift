/// Cancels an exactly dividing linear denominator while preserving its excluded root.
public enum RationalPolynomialCancellation {
    public struct Result: Equatable, Sendable {
        public let expression: String
        public let excludedValue: String
        public var display: String { "\(expression)；x ≠ \(excludedValue)" }
    }

    private static func operand(_ text: String) -> FormulaNode {
        let negative = text.hasPrefix("-")
        let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
        let value: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), value] : [value], close: .real)
    }

    private static func calculate(_ left: String, _ op: String, _ right: String) throws -> String {
        try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(left), .operatorSymbol(op), operand(right)], cursor: Cursor()))
    }

    public static func cancel(_ snapshot: EditorSnapshot) throws -> Result {
        try CalculusInputLimits.check(snapshot)
        let numerator: [FormulaNode], denominator: [FormulaNode]
        if snapshot.expression.count == 1, case let .fraction(top, bottom) = snapshot.expression[0] {
            numerator = top; denominator = bottom
        } else if snapshot.expression.count == 3, snapshot.expression[1] == .operatorSymbol("/"),
                  case let .paren(top, _) = snapshot.expression[0], case let .paren(bottom, _) = snapshot.expression[2] {
            numerator = top; denominator = bottom
        } else { throw ExactCalculation.Failure.unsupported }
        let top = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: numerator, cursor: Cursor()))
        let bottom = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: denominator, cursor: Cursor()))
        guard bottom.count == 2, bottom[1] != "0" else { throw ExactCalculation.Failure.unsupported }
        let root = try calculate(try calculate("0", "-", bottom[0]), "/", bottom[1])
        if top == ["0"] { return Result(expression: "0", excludedValue: root) }
        guard (2...17).contains(top.count) else { throw ExactCalculation.Failure.unsupported }
        let degree = top.count - 1
        var quotient = Array(repeating: "0", count: degree)
        quotient[degree - 1] = top[degree]
        if degree > 1 {
            for i in stride(from: degree - 1, through: 1, by: -1) {
                try Task<Never, Never>.checkCancellation()
                quotient[i - 1] = try calculate(top[i], "+", calculate(quotient[i], "*", root))
            }
        }
        guard try calculate(top[0], "+", calculate(quotient[0], "*", root)) == "0" else { throw ExactCalculation.Failure.unsupported }
        quotient = try quotient.map { try calculate($0, "/", bottom[1]) }
        var output = ""
        for i in quotient.indices.reversed() where quotient[i] != "0" {
            let negative = quotient[i].hasPrefix("-")
            let magnitude = negative ? String(quotient[i].dropFirst()) : quotient[i]
            let variable = i == 0 ? "" : i == 1 ? "x" : "x^\(i)"
            let term = i == 0 ? magnitude : magnitude == "1" ? variable : "(\(magnitude))×\(variable)"
            output += output.isEmpty ? (negative ? "-" : "") + term : (negative ? " - " : " + ") + term
        }
        return Result(expression: output.isEmpty ? "0" : output, excludedValue: root)
    }
}
