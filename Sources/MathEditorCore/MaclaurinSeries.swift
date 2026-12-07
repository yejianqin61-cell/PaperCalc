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
           base == [.variable("e")], exponent == [.variable("x")] {
            coefficients = try elementaryCoefficients(order: order, kind: .exponential, degrees: false)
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

    private enum Kind { case exponential, sine, cosine }
    private static func elementaryCoefficients(order: Int, kind: Kind, degrees: Bool) throws -> [String] {
        var factorial: Int64 = 1
        var result: [String] = []
        for degree in 0...order {
            try Task<Never, Never>.checkCancellation()
            if degree > 0 { factorial *= Int64(degree) }
            let included = kind == .exponential || (kind == .sine && !degree.isMultiple(of: 2)) || (kind == .cosine && degree.isMultiple(of: 2))
            guard included else { result.append("0"); continue }
            let negative = kind != .exponential && (degree / 2).isMultiple(of: 2) == false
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
