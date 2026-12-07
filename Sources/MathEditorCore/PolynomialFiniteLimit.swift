/// Exact finite-point limits of bounded rational polynomials and their quotients.
public enum PolynomialFiniteLimit {
    public enum Failure: Error, Equatable { case pole }
    private static func operand(_ text: String) -> FormulaNode {
        let negative = text.hasPrefix("-")
        let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
        let number: FormulaNode = parts.count == 1 ? .number(String(parts[0])) :
            .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), number] : [number], close: .real)
    }

    private static func calculate(_ a: String, _ operation: String, _ b: String) throws -> String {
        try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(a), .operatorSymbol(operation), operand(b)], cursor: Cursor()))
    }

    private static func value(_ coefficients: [String], at point: String) throws -> String {
        var result = "0"
        for coefficient in coefficients.reversed() {
            try Task<Never, Never>.checkCancellation()
            let expression: [FormulaNode] = [operand(result), .operatorSymbol("*"), operand(point),
                                             .operatorSymbol("+"), operand(coefficient)]
            result = try ExactCalculation.evaluate(EditorSnapshot(expression: expression, cursor: Cursor()))
        }
        return result
    }

    private static func derivative(_ coefficients: [String]) throws -> [String] {
        if coefficients.count <= 1 { return ["0"] }
        return try (1..<coefficients.count).map { try calculate(coefficients[$0], "*", String($0)) }
    }

    /// Evaluates a polynomial, or cancels common zeros in one polynomial quotient.
    public static func evaluate(_ snapshot: EditorSnapshot, approaching input: String) throws -> String {
        let point = try LinearSystemSolver.normalizedCoefficient(input)
        try CalculusInputLimits.check(snapshot)
        guard snapshot.expression.count == 1,
              case let .fraction(top, bottom) = snapshot.expression[0] else {
            return try value(PolynomialIntegral.coefficients(for: snapshot), at: point)
        }
        var numerator = try PolynomialIntegral.coefficients(for: EditorSnapshot(expression: top, cursor: Cursor()))
        var denominator = try PolynomialIntegral.coefficients(for: EditorSnapshot(expression: bottom, cursor: Cursor()))
        guard !denominator.allSatisfy({ $0 == "0" }) else { throw ExactCalculation.Failure.divisionByZero }
        while true {
            try Task<Never, Never>.checkCancellation()
            let n = try value(numerator, at: point)
            let d = try value(denominator, at: point)
            if d != "0" { return try calculate(n, "/", d) }
            guard n == "0" else { throw Failure.pole }
            numerator = try derivative(numerator)
            denominator = try derivative(denominator)
            guard !denominator.allSatisfy({ $0 == "0" }) else { throw ExactCalculation.Failure.divisionByZero }
        }
    }
}
