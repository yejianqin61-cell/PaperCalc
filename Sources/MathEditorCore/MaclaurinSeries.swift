/// Bounded exact Maclaurin polynomials with an explicit remainder order.
public enum MaclaurinSeries {
    public enum Failure: Error, Equatable { case invalidOrder, unsupported }

    public static func expand(_ snapshot: EditorSnapshot, order: Int, degrees: Bool = false) throws -> String {
        try Task<Never, Never>.checkCancellation()
        guard (0...16).contains(order) else { throw Failure.invalidOrder }
        try CalculusInputLimits.check(snapshot)
        let coefficients: [String]
        if snapshot.expression.count == 1,
           case let .power(base, exponent) = snapshot.expression[0],
           base == [.variable("e")] {
            let exponentCoefficients = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: exponent, cursor: Cursor()))
            guard exponentCoefficients.count <= 2 else { throw Failure.unsupported }
            let offset = exponentCoefficients[0]
            let scale = exponentCoefficients.count == 2 ? exponentCoefficients[1] : "0"
            let baseCoefficients = try exponentialCoefficients(order: order, scale: scale)
            if offset == "0" { coefficients = baseCoefficients }
            else {
                let factor = "e^(\(offset))"
                coefficients = baseCoefficients.map { coefficient in
                    guard coefficient != "0" else { return "0" }
                    let negative = coefficient.hasPrefix("-")
                    let magnitude = negative ? String(coefficient.dropFirst()) : coefficient
                    let body = magnitude == "1" ? factor : "\(magnitude)×\(factor)"
                    return (negative ? "-" : "") + body
                }
            }
        } else if snapshot.expression.count == 1,
                  case let .function(name, argument, _) = snapshot.expression[0],
                  name == "sin" || name == "cos" {
            let parts = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: argument, cursor: Cursor()))
            guard parts.count <= 2 else { throw Failure.unsupported }
            let scale = parts.count == 2 ? parts[1] : "0"
            var kind: Kind = name == "sin" ? .sine : .cosine
            var negate = false
            if parts[0] != "0" {
                guard degrees, let offset = Int64(parts[0]), offset.isMultiple(of: 90) else { throw Failure.unsupported }
                let quadrant = ((offset / 90) % 4 + 4) % 4
                if name == "sin" {
                    kind = quadrant.isMultiple(of: 2) ? .sine : .cosine
                    negate = quadrant >= 2
                } else {
                    kind = quadrant.isMultiple(of: 2) ? .cosine : .sine
                    negate = quadrant == 1 || quadrant == 2
                }
            }
            let baseCoefficients = try elementaryCoefficients(order: order, kind: kind, scale: scale, degrees: degrees)
            coefficients = negate ? baseCoefficients.map { coefficient in
                guard coefficient != "0" else { return "0" }
                return coefficient.hasPrefix("-") ? String(coefficient.dropFirst()) : "-" + coefficient
            } : baseCoefficients
        } else {
            coefficients = try PolynomialIntegral.normalizedCoefficients(for: snapshot)
        }
        var terms: [String] = []
        for degree in 0...order {
            try Task<Never, Never>.checkCancellation()
            guard degree < coefficients.count else { continue }
            let coefficient = coefficients[degree]
            guard coefficient != "0" else { continue }
            let negative = coefficient.hasPrefix("-")
            let magnitude = negative ? String(coefficient.dropFirst()) : coefficient
            let body: String
            if degree == 0 { body = magnitude }
            else {
                let variable = degree == 1 ? "x" : "x^\(degree)"
                body = magnitude == "1" ? variable : "(\(magnitude))×\(variable)"
            }
            if terms.isEmpty { terms.append((negative ? "-" : "") + body) }
            else { terms.append((negative ? " - " : " + ") + body) }
        }
        let polynomial = terms.isEmpty ? "0" : terms.joined()
        return polynomial + " + O(x^\(order + 1))"
    }

    private static func operand(_ text: String) -> FormulaNode {
        let negative = text.hasPrefix("-")
        let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
        let number: FormulaNode = parts.count == 1 ? .number(String(parts[0])) :
            .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), number] : [number], close: .real)
    }

    private static func exponentialCoefficients(order: Int, scale: String) throws -> [String] {
        var coefficients = ["1"]
        guard order > 0 else { return coefficients }
        for degree in 1...order {
            try Task<Never, Never>.checkCancellation()
            let nodes: [FormulaNode] = [operand(coefficients[degree - 1]), .operatorSymbol("*"), operand(scale),
                                        .operatorSymbol("/"), .number(String(degree))]
            coefficients.append(try ExactCalculation.evaluate(EditorSnapshot(expression: nodes, cursor: Cursor())))
        }
        return coefficients
    }

    private enum Kind { case sine, cosine }
    private static func elementaryCoefficients(order: Int, kind: Kind, scale: String, degrees: Bool) throws -> [String] {
        let base = try exponentialCoefficients(order: order, scale: scale)
        var result: [String] = []
        for degree in 0...order {
            try Task<Never, Never>.checkCancellation()
            let included = (kind == .sine && !degree.isMultiple(of: 2)) || (kind == .cosine && degree.isMultiple(of: 2))
            guard included else { result.append("0"); continue }
            let raw = base[degree]
            guard raw != "0" else { result.append("0"); continue }
            let negative = raw.hasPrefix("-") != !(degree / 2).isMultiple(of: 2)
            let magnitude = raw.hasPrefix("-") ? String(raw.dropFirst()) : raw
            let coefficient: String
            if degrees && degree > 0 {
                let angle = degree == 1 ? "π/180" : "(π/180)^\(degree)"
                if magnitude == "1" { coefficient = angle }
                else if magnitude.hasPrefix("1/") { coefficient = "\(angle)/\(magnitude.dropFirst(2))" }
                else { coefficient = "\(magnitude)×\(angle)" }
            } else {
                coefficient = magnitude
            }
            result.append((negative ? "-" : "") + coefficient)
        }
        return result
    }
}
