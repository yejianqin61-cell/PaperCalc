/// Exact radical and absolute-value identities over real x.
public enum RadicalIdentitySimplifier {
    private static func powerDegree(_ node: FormulaNode) -> Int? {
        guard case let .power(base, exponent) = node, base == [.variable("x")], exponent.count == 1,
              case let .number(text) = exponent[0], !text.isEmpty, text.utf8.count <= 2,
              text.utf8.allSatisfy({ (48...57).contains($0) }), let value = Int(text), (1...16).contains(value) else { return nil }
        return value
    }
    public static func simplify(_ snapshot: EditorSnapshot) throws -> String {
        try Task<Never, Never>.checkCancellation()
        try CalculusInputLimits.check(snapshot)
        guard snapshot.expression.count == 1 else { throw ExactCalculation.Failure.unsupported }
        let node = snapshot.expression[0], x = FormulaNode.variable("x")
        if case let .power(base, exponent) = node, base.count == 1, exponent == [.number("2")] {
            if case let .radical(index: nil, radicand: body) = base[0], body == [x] { return "x；x ≥ 0" }
            if case let .abs(body, close: .real) = base[0], body == [x] { return "x^2" }
        }
        if case let .abs(body, close: .real) = node {
            if body == [.operatorSymbol("-"), x] { return "|x|" }
            if body.count == 1, let degree = powerDegree(body[0]), degree.isMultiple(of: 2) { return "x^\(degree)" }
        }
        if case let .radical(index: nil, radicand: body) = node {
            let coefficient: Int, power: FormulaNode
            if body.count == 1 { coefficient = 1; power = body[0] }
            else if body.count == 2, case let .number(text) = body[0], let value = Int(text), (1...1_000_000).contains(value) {
                coefficient = value; power = body[1]
            } else if body.count == 3, case let .number(text) = body[0], let value = Int(text), (1...1_000_000).contains(value), body[1] == .operatorSymbol("*") {
                coefficient = value; power = body[2]
            } else { throw ExactCalculation.Failure.unsupported }
            guard let degree = powerDegree(power), degree.isMultiple(of: 2) else { throw ExactCalculation.Failure.unsupported }
            let root = Int(Double(coefficient).squareRoot())
            guard root * root == coefficient else { throw ExactCalculation.Failure.unsupported }
            let half = degree / 2
            let variable: String
            if half.isMultiple(of: 2) { variable = "x^\(half)" }
            else { variable = half == 1 ? "|x|" : "|x|^\(half)" }
            try Task<Never, Never>.checkCancellation()
            return root == 1 ? variable : "\(root)×\(variable)"
        }
        throw ExactCalculation.Failure.unsupported
    }
}
