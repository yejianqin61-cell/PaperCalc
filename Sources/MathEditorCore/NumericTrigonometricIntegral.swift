import Foundation

/// Approximate finite integrals of sin(x) and cos(x), with bounded work.
public enum NumericTrigonometricIntegral {
    public static func supports(_ snapshot: EditorSnapshot) -> Bool {
        guard snapshot.expression.count == 1,
              case let .integral(_, _, body, variable) = snapshot.expression[0], variable == "x",
              body.count == 1, case let .function(name, argument, _) = body[0],
              (name == "sin" || name == "cos"), argument == [.variable("x")] else { return false }
        return true
    }

    public static func evaluate(_ snapshot: EditorSnapshot, degrees: Bool) throws -> String {
        try CalculusInputLimits.check(snapshot)
        guard supports(snapshot), case let .integral(lower, upper, body, _) = snapshot.expression[0],
              case let .function(name, _, _) = body[0] else { throw ExactCalculation.Failure.unsupported }
        func asDouble(_ exact: String) throws -> Double {
            let parts = exact.split(separator: "/")
            guard let numerator = Double(parts[0]), let denominator = Double(parts.count == 2 ? String(parts[1]) : "1") else {
                throw ExactCalculation.Failure.outOfRange
            }
            let value = numerator / denominator
            guard value.isFinite else { throw ExactCalculation.Failure.outOfRange }
            return value
        }
        let exactA = try ExactCalculation.evaluate(EditorSnapshot(expression: lower, cursor: Cursor()))
        let exactB = try ExactCalculation.evaluate(EditorSnapshot(expression: upper, cursor: Cursor()))
        let a = try asDouble(exactA), b = try asDouble(exactB)
        guard abs(a) <= 10_000, abs(b) <= 10_000 else { throw ExactCalculation.Failure.outOfRange }
        let widthNodes: [FormulaNode] = [.paren(upper, close: .real), .operatorSymbol("-"), .paren(lower, close: .real)]
        let exactWidth = try ExactCalculation.evaluate(EditorSnapshot(expression: widthNodes, cursor: Cursor()))
        let width = try asDouble(exactWidth)
        guard abs(width) <= 1_000 else { throw ExactCalculation.Failure.outOfRange }
        if width == 0 { return "0" }
        guard a != b else { throw ExactCalculation.Failure.outOfRange }
        guard abs(width) >= max(a.ulp, b.ulp) * 128 else { throw ExactCalculation.Failure.outOfRange }
        let factor = degrees ? Double.pi / 180 : 1.0
        var count = max(2, Int(ceil(abs(width * factor) / (Double.pi / 8))))
        if count % 2 != 0 { count += 1 }
        func simpson(_ n: Int) throws -> Double {
            let step = width / Double(n)
            func f(_ x: Double) -> Double { name == "sin" ? sin(x * factor) : cos(x * factor) }
            var total = f(a) + f(b), correction = 0.0
            for i in 1..<n {
                if i % 64 == 0 { try Task<Never, Never>.checkCancellation() }
                let term = (i % 2 == 0 ? 2.0 : 4.0) * f(a + Double(i) * step)
                let adjusted = term - correction
                let next = total + adjusted
                correction = (next - total) - adjusted
                total = next
            }
            return total * step / 3
        }
        var previous = try simpson(count)
        while count <= 65_536 {
            try Task<Never, Never>.checkCancellation()
            count *= 2
            let current = try simpson(count)
            let errorEstimate = abs(current - previous) / 15
            if current.isFinite, errorEstimate <= 1e-11 * max(1, abs(current)) {
                let corrected = current + (current - previous) / 15
                return String(format: "%.15g", locale: Locale(identifier: "en_US_POSIX"), corrected == 0 ? 0 : corrected)
            }
            previous = current
        }
        throw ExactCalculation.Failure.outOfRange
    }
}
