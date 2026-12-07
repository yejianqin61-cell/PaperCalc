/// Bounded equations base^x = target when an integer exponent is provable.
public enum IntegerExponentialEquation {
    private static func parts(_ snapshot: EditorSnapshot) -> (UInt64, [FormulaNode])? {
        let nodes = snapshot.expression
        guard (3...4).contains(nodes.count), let equal = nodes.firstIndex(of: .operatorSymbol("=")),
              nodes.filter({ $0 == .operatorSymbol("=") }).count == 1 else { return nil }
        let left = Array(nodes[..<equal]), right = Array(nodes.dropFirst(equal + 1))
        func base(_ side: [FormulaNode]) -> UInt64? {
            guard side.count == 1, case let .power(base, exponent) = side[0], exponent == [.variable("x")],
                  base.count == 1, case let .number(text) = base[0], !text.isEmpty, text.utf8.count <= 7,
                  text.utf8.allSatisfy({ (48...57).contains($0) }), let value = UInt64(text),
                  (2...1_000_000).contains(value) else { return nil }
            return value
        }
        func target(_ side: [FormulaNode]) -> Bool {
            let positive = side.first == .operatorSymbol("-") ? Array(side.dropFirst()) : side
            guard positive.count == 1 else { return false }
            switch positive[0] {
            case .number: return true
            case let .fraction(top, bottom):
                guard top.count == 1, bottom.count == 1, case .number = top[0], case .number = bottom[0] else { return false }
                return true
            default: return false
            }
        }
        if let value = base(left), target(right) { return (value, right) }
        if let value = base(right), target(left) { return (value, left) }
        return nil
    }
    public static func isCandidate(_ snapshot: EditorSnapshot) -> Bool { parts(snapshot) != nil }
    public static func solve(_ snapshot: EditorSnapshot) throws -> String {
        try Task<Never, Never>.checkCancellation()
        try CalculusInputLimits.check(snapshot)
        guard let (base, target) = parts(snapshot) else { throw ExactCalculation.Failure.unsupported }
        let exact = try ExactCalculation.evaluate(EditorSnapshot(expression: target, cursor: Cursor()))
        if exact == "0" || exact.hasPrefix("-") {
            try Task<Never, Never>.checkCancellation()
            return "无实数解"
        }
        let values = exact.split(separator: "/")
        guard (1...2).contains(values.count), let numerator = UInt64(values[0]),
              let denominator = values.count == 2 ? UInt64(values[1]) : 1, denominator > 0 else {
            throw ExactCalculation.Failure.outOfRange
        }
        guard numerator == 1 || denominator == 1 else { throw ExactCalculation.Failure.unsupported }
        var value = denominator == 1 ? numerator : denominator
        var exponent = 0
        while value > 1 && value.isMultiple(of: base) {
            try Task<Never, Never>.checkCancellation()
            value /= base
            exponent += 1
        }
        guard value == 1 else { throw ExactCalculation.Failure.unsupported }
        try Task<Never, Never>.checkCancellation()
        return "x = \(denominator == 1 ? exponent : -exponent)"
    }
}
