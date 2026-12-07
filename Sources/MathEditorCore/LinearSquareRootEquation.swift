/// A bounded equation sqrt(a*x+b) = c, with a nonzero and c a numeric literal.
public enum LinearSquareRootEquation {
    private static func operand(_ text: String) -> FormulaNode {
        let negative = text.hasPrefix("-")
        let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
        let value: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), value] : [value], close: .real)
    }
    private static func calculate(_ a: String, _ operation: String, _ b: String) throws -> String {
        try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(a), .operatorSymbol(operation), operand(b)], cursor: Cursor()))
    }
    private static func parts(_ snapshot: EditorSnapshot) -> (radicand: [FormulaNode], target: [FormulaNode])? {
        let nodes = snapshot.expression
        guard (3...4).contains(nodes.count), let equal = nodes.firstIndex(of: .operatorSymbol("=")),
              nodes.filter({ $0 == .operatorSymbol("=") }).count == 1 else { return nil }
        let left = Array(nodes[..<equal]), right = Array(nodes.dropFirst(equal + 1))
        func radical(_ side: [FormulaNode]) -> [FormulaNode]? {
            guard side.count == 1, case let .radical(index: nil, radicand: body) = side[0], body.count <= 32 else { return nil }
            guard body.filter({ $0 == .variable("x") }).count == 1,
                  body.allSatisfy({ node in
                      switch node {
                      case .number, .variable("x"): return true
                      case let .operatorSymbol(op): return ["+", "-", "*"].contains(op)
                      default: return false
                      }
                  }) else { return nil }
            return body
        }
        func literal(_ side: [FormulaNode]) -> Bool {
            if side.count == 1, case .number = side[0] { return true }
            if side.count == 2, side[0] == .operatorSymbol("-"), case .number = side[1] { return true }
            return false
        }
        if let body = radical(left), literal(right) { return (body, right) }
        if let body = radical(right), literal(left) { return (body, left) }
        return nil
    }
    public static func isCandidate(_ snapshot: EditorSnapshot) -> Bool { parts(snapshot) != nil }
    public static func solve(_ snapshot: EditorSnapshot) throws -> String {
        try Task<Never, Never>.checkCancellation()
        try CalculusInputLimits.check(snapshot)
        guard let input = parts(snapshot) else { throw ExactCalculation.Failure.unsupported }
        let coefficients = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: input.radicand, cursor: Cursor()))
        guard coefficients.count == 2, coefficients[1] != "0" else { throw ExactCalculation.Failure.unsupported }
        let target = try ExactCalculation.evaluate(EditorSnapshot(expression: input.target, cursor: Cursor()))
        if target.hasPrefix("-") {
            try Task<Never, Never>.checkCancellation()
            return "无实数解"
        }
        let square = try calculate(target, "*", target)
        let root = try calculate(calculate(square, "-", coefficients[0]), "/", coefficients[1])
        guard try calculate(calculate(coefficients[1], "*", root), "+", coefficients[0]) == square else {
            throw ExactCalculation.Failure.undefined
        }
        try Task<Never, Never>.checkCancellation()
        return "x = \(root)"
    }
}
