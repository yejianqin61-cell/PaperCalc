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
            let exponentCoefficients = try PolynomialIntegral.coefficients(for: EditorSnapshot(expression: exponent, cursor: Cursor()))
            guard exponentCoefficients.count <= 2, exponentCoefficients[0] == "0" else { throw Failure.unsupported }
            let scale = exponentCoefficients.count == 2 ? exponentCoefficients[1] : "0"
            coefficients = try exponentialCoefficients(order: order, scale: scale)
        } else if snapshot.expression.count == 1,
                  case let .function(name, argument, _) = snapshot.expression[0],
                  argument == [.variable("x")], name == "sin" || name == "cos" {
            coefficients = try elementaryCoefficients(order: order, kind: name == "sin" ? .sine : .cosine, degrees: degrees)
        } else {
            coefficients = try PolynomialIntegral.coefficients(for: snapshot)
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
    private static func elementaryCoefficients(order: Int, kind: Kind, degrees: Bool) throws -> [String] {
        var factorial: Int64 = 1
        var result: [String] = []
        for degree in 0...order {
            try Task<Never, Never>.checkCancellation()
            if degree > 0 { factorial *= Int64(degree) }
            let included = (kind == .sine && !degree.isMultiple(of: 2)) || (kind == .cosine && degree.isMultiple(of: 2))
            guard included else { result.append("0"); continue }
            let negative = (degree / 2).isMultiple(of: 2) == false
            let coefficient: String
            if degrees && degree > 0 {
                let angle = degree == 1 ? "π/180" : "(π/180)^\(degree)"
                coefficient = factorial == 1 ? angle : "\(angle)/\(factorial)"
            } else {
                coefficient = factorial == 1 ? "1" : "1/\(factorial)"
            }
            result.append((negative ? "-" : "") + coefficient)
        }
        return result
    }
}
