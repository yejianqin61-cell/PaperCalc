/// A bounded linear-or-constant over linear-or-constant equation equal to zero.
public enum LinearRationalEquation {
    private static func operand(_ text: String) -> FormulaNode {
        let negative = text.hasPrefix("-")
        let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
        let value: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), value] : [value], close: .real)
    }
    private static func calculate(_ a: String, _ operation: String, _ b: String) throws -> String {
        try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(a), .operatorSymbol(operation), operand(b)], cursor: Cursor()))
    }
    /// Unwrap only complete parentheses enclosing an entire fraction cell.
    private static func unwrapped(_ nodes: [FormulaNode]) -> [FormulaNode]? {
        var current = nodes
        for _ in 0..<8 {
            guard current.count == 1, case let .paren(content, close) = current[0] else { return current }
            guard close == .real, !content.isEmpty else { return nil }
            current = content
        }
        if current.count == 1, case .paren = current[0] { return nil }
        return current
    }
    private static func flat(_ nodes: [FormulaNode]) -> Bool {
        nodes.count <= 32 && nodes.allSatisfy { node in
            switch node {
            case .number, .variable("x"): return true
            case let .operatorSymbol(op): return ["+", "-", "*"].contains(op)
            default: return false
            }
        }
    }
    /// Only route flat, visibly linear fraction cells; other solvers keep their inputs.
    public static func isCandidate(_ snapshot: EditorSnapshot) -> Bool {
        let nodes = snapshot.expression
        guard nodes.count == 3, nodes[1] == .operatorSymbol("=") else { return false }
        let fraction: FormulaNode
        if nodes[2] == .number("0") { fraction = nodes[0] }
        else if nodes[0] == .number("0") { fraction = nodes[2] }
        else { return false }
        guard case let .fraction(rawTop, rawBottom) = fraction,
              let top = unwrapped(rawTop), let bottom = unwrapped(rawBottom), flat(top), flat(bottom) else { return false }
        return top.filter { $0 == .variable("x") }.count <= 1 && bottom.filter { $0 == .variable("x") }.count <= 1
    }
    public static func solve(_ snapshot: EditorSnapshot) throws -> String {
        try Task<Never, Never>.checkCancellation()
        try CalculusInputLimits.check(snapshot)
        guard isCandidate(snapshot) else { throw ExactCalculation.Failure.unsupported }
        let node = snapshot.expression[0] == .number("0") ? snapshot.expression[2] : snapshot.expression[0]
        guard case let .fraction(rawTop, rawBottom) = node,
              let top = unwrapped(rawTop), let bottom = unwrapped(rawBottom) else { throw ExactCalculation.Failure.unsupported }
        let numerator = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: top, cursor: Cursor()))
        let denominator = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: bottom, cursor: Cursor()))
        guard numerator.count <= 2, denominator.count <= 2, denominator != ["0"] else {
            throw ExactCalculation.Failure.unsupported
        }
        if numerator.count == 1 {
            try Task<Never, Never>.checkCancellation()
            guard numerator[0] == "0" else { return "无实数解" }
            guard denominator.count == 2 else { return "无穷多解" }
            let excluded = try calculate(calculate("0", "-", denominator[0]), "/", denominator[1])
            return "无穷多解（x ≠ \(excluded)）"
        }
        let root = try calculate(calculate("0", "-", numerator[0]), "/", numerator[1])
        let denominatorAtRoot = denominator.count == 2 ? try calculate(denominator[0], "+", calculate(denominator[1], "*", root)) : denominator[0]
        try Task<Never, Never>.checkCancellation()
        return denominatorAtRoot == "0" ? "无实数解" : "x = \(root)"
    }
}
