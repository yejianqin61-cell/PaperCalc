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

    private static func divideByRoot(_ coefficients: [String], point: String) throws -> [String] {
        guard coefficients.count > 1 else {
            guard coefficients[0] == "0" else { throw ExactCalculation.Failure.undefined }
            return ["0"]
        }
        var quotient = Array(repeating: "0", count: coefficients.count - 1)
        quotient[quotient.count - 1] = coefficients[coefficients.count - 1]
        if quotient.count > 1 {
            for index in stride(from: quotient.count - 2, through: 0, by: -1) {
                try Task<Never, Never>.checkCancellation()
                quotient[index] = try calculate(coefficients[index + 1], "+", calculate(point, "*", quotient[index + 1]))
            }
        }
        let remainder = try calculate(coefficients[0], "+", calculate(point, "*", quotient[0]))
        guard remainder == "0" else { throw ExactCalculation.Failure.undefined }
        return quotient
    }

    /// Evaluates a polynomial, or cancels common zeros in one polynomial quotient.
    public static func evaluate(_ snapshot: EditorSnapshot, approaching input: String) throws -> String {
        try Task<Never, Never>.checkCancellation()
        guard input.utf8.count <= 1024 else { throw ExactCalculation.Failure.outOfRange }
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
            numerator = try divideByRoot(numerator, point: point)
            denominator = try divideByRoot(denominator, point: point)
            guard !denominator.allSatisfy({ $0 == "0" }) else { throw ExactCalculation.Failure.divisionByZero }
        }
    }
}
