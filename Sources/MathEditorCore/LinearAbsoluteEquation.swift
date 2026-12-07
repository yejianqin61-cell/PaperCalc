/// A bounded equation |a*x+b| = c, with a nonzero and c a numeric literal.
public enum LinearAbsoluteEquation {
    private static func operand(_ text: String) -> FormulaNode {
        let negative = text.hasPrefix("-")
        let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
        let value: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), value] : [value], close: .real)
    }
    private static func calculate(_ a: String, _ operation: String, _ b: String) throws -> String {
        try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(a), .operatorSymbol(operation), operand(b)], cursor: Cursor()))
    }
    private static func parts(_ snapshot: EditorSnapshot) -> (body: [FormulaNode], target: [FormulaNode])? {
        let nodes = snapshot.expression
        guard (3...4).contains(nodes.count), let equal = nodes.firstIndex(of: .operatorSymbol("=")),
              nodes.filter({ $0 == .operatorSymbol("=") }).count == 1 else { return nil }
        let left = Array(nodes[..<equal]), right = Array(nodes.dropFirst(equal + 1))
        func absolute(_ side: [FormulaNode]) -> [FormulaNode]? {
            guard side.count == 1, case let .abs(body, close: .real) = side[0], body.count <= 32,
                  body.filter({ $0 == .variable("x") }).count == 1,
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
        if let body = absolute(left), literal(right) { return (body, right) }
        if let body = absolute(right), literal(left) { return (body, left) }
        return nil
    }
    public static func isCandidate(_ snapshot: EditorSnapshot) -> Bool { parts(snapshot) != nil }
    public static func solve(_ snapshot: EditorSnapshot) throws -> String {
        try Task<Never, Never>.checkCancellation()
        try CalculusInputLimits.check(snapshot)
        guard let input = parts(snapshot) else { throw ExactCalculation.Failure.unsupported }
        let coefficients = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: input.body, cursor: Cursor()))
        guard coefficients.count == 2, coefficients[1] != "0" else { throw ExactCalculation.Failure.unsupported }
        let target = try ExactCalculation.evaluate(EditorSnapshot(expression: input.target, cursor: Cursor()))
        try Task<Never, Never>.checkCancellation()
        if target.hasPrefix("-") { return "无实数解" }
        func root(for value: String) throws -> String {
            let result = try calculate(calculate(value, "-", coefficients[0]), "/", coefficients[1])
            guard try calculate(calculate(coefficients[1], "*", result), "+", coefficients[0]) == value else {
                throw ExactCalculation.Failure.undefined
            }
            return result
        }
        let positive = try root(for: target)
        if target == "0" { return "x = \(positive)" }
        let negative = try root(for: calculate("0", "-", target))
        try Task<Never, Never>.checkCancellation()
        let roots = coefficients[1].hasPrefix("-") ? [positive, negative] : [negative, positive]
        return "x = " + roots.joined(separator: ", ")
    }
}
