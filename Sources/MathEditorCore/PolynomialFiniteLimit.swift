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

    private static func rationalLimit(_ initialNumerator: [String], _ initialDenominator: [String], point: String) throws -> String {
        var numerator = initialNumerator, denominator = initialDenominator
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

    /// Evaluates a polynomial, or cancels common zeros in one polynomial quotient.
    public static func evaluate(_ snapshot: EditorSnapshot, approaching input: String, degrees: Bool = false) throws -> String {
        try Task<Never, Never>.checkCancellation()
        guard input.utf8.count <= 1024 else { throw ExactCalculation.Failure.outOfRange }
        let point = try LinearSystemSolver.normalizedCoefficient(input)
        try CalculusInputLimits.check(snapshot)
        guard snapshot.expression.count == 1,
              case let .fraction(top, bottom) = snapshot.expression[0] else {
            return try value(PolynomialIntegral.coefficients(for: snapshot), at: point)
        }
        if top.count == 1, case let .function("sin", argument, _) = top[0] {
            var phase = try PolynomialIntegral.coefficients(for: EditorSnapshot(expression: argument, cursor: Cursor()))
            let denominator = try PolynomialIntegral.coefficients(for: EditorSnapshot(expression: bottom, cursor: Cursor()))
            let phaseAtPoint = try value(phase, at: point)
            if degrees, let angle = Int64(phaseAtPoint), angle.isMultiple(of: 30), !angle.isMultiple(of: 180) {
                let residue = ((angle / 30) % 12 + 12) % 12
                let sine: String
                switch residue {
                case 1, 5: sine = "1/2"
                case 3: sine = "1"
                case 7, 11: sine = "-1/2"
                case 9: sine = "-1"
                default: throw ExactCalculation.Failure.unsupported
                }
                guard !denominator.allSatisfy({ $0 == "0" }) else { throw ExactCalculation.Failure.divisionByZero }
                let divisor = try value(denominator, at: point)
                guard divisor != "0" else { throw Failure.pole }
                return try calculate(sine, "/", divisor)
            }
            var negative = false
            if phaseAtPoint != "0" {
                guard degrees, let phaseInteger = Int64(phaseAtPoint), phaseInteger.isMultiple(of: 180) else {
                    throw ExactCalculation.Failure.unsupported
                }
                negative = !(phaseInteger / 180).isMultiple(of: 2)
                phase[0] = try calculate(phase[0], "-", phaseAtPoint)
            }
            var ratio = try rationalLimit(phase, denominator, point: point)
            if negative { ratio = try calculate("0", "-", ratio) }
            guard degrees, ratio != "0" else { return ratio }
            let coefficient = try calculate(ratio, "/", "180")
            let expression: [FormulaNode] = [operand(coefficient), .operatorSymbol("*"), .variable("pi")]
            return try ExactCalculation.piMultiple(for: EditorSnapshot(expression: expression, cursor: Cursor())).piMultipleExact
        }
        let numerator = try PolynomialIntegral.coefficients(for: EditorSnapshot(expression: top, cursor: Cursor()))
        let denominator = try PolynomialIntegral.coefficients(for: EditorSnapshot(expression: bottom, cursor: Cursor()))
        return try rationalLimit(numerator, denominator, point: point)
    }
}
