/// Exact simplification of bounded nonnegative integer radicals.
public enum ConstantRadicalSimplifier {
    private struct Radical {
        let degree: Int
        let value: UInt64
    }
    private static func parse(_ node: FormulaNode) -> Radical? {
        guard case let .radical(index, radicand) = node, radicand.count == 1,
              case let .number(text) = radicand[0], !text.isEmpty, text.utf8.count <= 6,
              text.utf8.allSatisfy({ (48...57).contains($0) }), let value = UInt64(text), value <= 100_000 else { return nil }
        let degree: Int
        if index == nil { degree = 2 }
        else if index == [.number("3")] { degree = 3 }
        else { return nil }
        return Radical(degree: degree, value: value)
    }
    private static func factor(_ value: UInt64, degree: Int) throws -> (outside: UInt64, inside: UInt64) {
        if value == 0 { return (0, 1) }
        var remaining = value, divisor: UInt64 = 2, outside: UInt64 = 1, inside: UInt64 = 1
        while divisor <= remaining / divisor {
            if divisor.isMultiple(of: 64) { try Task<Never, Never>.checkCancellation() }
            var count = 0
            while remaining.isMultiple(of: divisor) { remaining /= divisor; count += 1 }
            for _ in 0..<(count / degree) { outside *= divisor }
            for _ in 0..<(count % degree) { inside *= divisor }
            divisor += 1
        }
        if remaining > 1 { inside *= remaining }
        return (outside, inside)
    }
    private static func gcd(_ a: UInt64, _ b: UInt64) -> UInt64 {
        var x = a, y = b
        while y != 0 { (x, y) = (y, x % y) }
        return x
    }
    private static func format(_ outside: UInt64, _ inside: UInt64, degree: Int, denominator: UInt64 = 1) -> String {
        if outside == 0 { return "0" }
        let divisor = gcd(outside, denominator)
        let numerator = outside / divisor, bottom = denominator / divisor
        let coefficient = bottom == 1 ? String(numerator) : "\(numerator)/\(bottom)"
        if inside == 1 { return coefficient }
        let root = degree == 2 ? "sqrt(\(inside))" : "cbrt(\(inside))"
        return numerator == bottom ? root : "(\(coefficient))×\(root)"
    }
    public static func simplify(_ snapshot: EditorSnapshot) throws -> String {
        try Task<Never, Never>.checkCancellation()
        try CalculusInputLimits.check(snapshot)
        let nodes = snapshot.expression
        if nodes.count == 1, let radical = parse(nodes[0]) {
            let parts = try factor(radical.value, degree: radical.degree)
            return format(parts.outside, parts.inside, degree: radical.degree)
        }
        if nodes.count == 3, nodes[1] == .operatorSymbol("+"), let left = parse(nodes[0]), let right = parse(nodes[2]),
           left.degree == 2, right.degree == 2 {
            let a = try factor(left.value, degree: 2), b = try factor(right.value, degree: 2)
            if a.outside == 0 { return format(b.outside, b.inside, degree: 2) }
            if b.outside == 0 { return format(a.outside, a.inside, degree: 2) }
            guard a.inside == b.inside else { throw ExactCalculation.Failure.unsupported }
            return format(a.outside + b.outside, a.inside, degree: 2)
        }
        let left: Radical, right: Radical
        if nodes.count == 1, case let .fraction(top, bottom) = nodes[0], top.count == 1, bottom.count == 1,
           let a = parse(top[0]), let b = parse(bottom[0]) { (left, right) = (a, b) }
        else if nodes.count == 3, nodes[1] == .operatorSymbol("/"), let a = parse(nodes[0]), let b = parse(nodes[2]) { (left, right) = (a, b) }
        else { throw ExactCalculation.Failure.unsupported }
        guard left.degree == 2, right.degree == 2 else { throw ExactCalculation.Failure.unsupported }
        guard right.value != 0 else { throw ExactCalculation.Failure.divisionByZero }
        // sqrt(a)/sqrt(b) = sqrt(a*b)/b for nonnegative a and positive b.
        let parts = try factor(left.value * right.value, degree: 2)
        try Task<Never, Never>.checkCancellation()
        return format(parts.outside, parts.inside, degree: 2, denominator: right.value)
    }
}
