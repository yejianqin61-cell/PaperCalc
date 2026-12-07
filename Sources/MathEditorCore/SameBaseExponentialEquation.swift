/// Bounded equal-base exponential equation with one linear exponent.
public enum SameBaseExponentialEquation {
    private static func operand(_ text: String) -> FormulaNode {
        let negative = text.hasPrefix("-")
        let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
        let value: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), value] : [value], close: .real)
    }
    private static func calculate(_ a: String, _ op: String, _ b: String) throws -> String {
        try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(a), .operatorSymbol(op), operand(b)], cursor: Cursor()))
    }
    private static func parts(_ snapshot: EditorSnapshot) -> (linear: [FormulaNode], constant: [FormulaNode])? {
        let nodes = snapshot.expression
        guard nodes.count == 3, nodes[1] == .operatorSymbol("="),
              case let .power(leftBase, left) = nodes[0], case let .power(rightBase, right) = nodes[2],
              leftBase == rightBase, leftBase.count == 1 else { return nil }
        switch leftBase[0] {
        case .variable("e"): break
        case let .number(text):
            guard !text.isEmpty, text.utf8.count <= 7, text.utf8.allSatisfy({ (48...57).contains($0) }),
                  let value = Int(text), (2...1_000_000).contains(value) else { return nil }
        default: return nil
        }
        func linear(_ value: [FormulaNode]) -> Bool {
            value.count <= 32 && value.filter({ $0 == .variable("x") }).count == 1 && value.allSatisfy { node in
                switch node {
                case .number, .variable("x"): return true
                case let .operatorSymbol(op): return ["+", "-", "*"].contains(op)
                default: return false
                }
            }
        }
        func literal(_ value: [FormulaNode]) -> Bool {
            let unsigned = value.first == .operatorSymbol("-") ? Array(value.dropFirst()) : value
            guard unsigned.count == 1 else { return false }
            switch unsigned[0] {
            case .number: return true
            case let .fraction(a, b):
                guard a.count == 1, b.count == 1, case .number = a[0], case .number = b[0] else { return false }
                return true
            default: return false
            }
        }
        if linear(left), literal(right) { return (left, right) }
        if linear(right), literal(left) { return (right, left) }
        return nil
    }
    public static func isCandidate(_ snapshot: EditorSnapshot) -> Bool { parts(snapshot) != nil }
    public static func solve(_ snapshot: EditorSnapshot) throws -> String {
        try Task<Never, Never>.checkCancellation()
        try CalculusInputLimits.check(snapshot)
        guard let input = parts(snapshot) else { throw ExactCalculation.Failure.unsupported }
        let terms = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: input.linear, cursor: Cursor()))
        guard terms.count == 2, terms[1] != "0" else { throw ExactCalculation.Failure.unsupported }
        let target = try ExactCalculation.evaluate(EditorSnapshot(expression: input.constant, cursor: Cursor()))
        let root = try calculate(calculate(target, "-", terms[0]), "/", terms[1])
        guard try calculate(calculate(terms[1], "*", root), "+", terms[0]) == target else { throw ExactCalculation.Failure.undefined }
        try Task<Never, Never>.checkCancellation()
        return "x = \(root)"
    }
}
