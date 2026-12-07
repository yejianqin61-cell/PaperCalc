/// A cubic with a verified bounded rational factor and independently checked real roots.
public struct CubicEquationRequest: Sendable {
    public let expression: String
    public let roots: [String]
    public let steps: [String]
    private let radicalQuotient: QuadraticEquationRequest?
    private let rationalFactor: String?

    public var radicalPresentation: (negative: String, positive: String, magnitude: String, factor: String)? {
        guard let quadratic = radicalQuotient, let factor = rationalFactor,
              quadratic.roots.count == 2, let magnitude = quadratic.radicalDecimalMagnitude else { return nil }
        return (quadratic.roots[0], quadratic.roots[1], magnitude, factor)
    }

    private static func operand(_ text: String) -> FormulaNode {
        let negative = text.hasPrefix("-")
        let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
        let node: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), node] : [node], close: .real)
    }

    private static func calculate(_ left: String, _ operation: String, _ right: String) throws -> String {
        try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(left), .operatorSymbol(operation), operand(right)], cursor: Cursor()))
    }

    private static func lessThan(_ left: String, _ right: String) -> Bool {
        func components(_ value: String) -> (Int64, Int64) {
            let parts = value.split(separator: "/")
            return (Int64(parts[0])!, parts.count == 2 ? Int64(parts[1])! : 1)
        }
        let (a, b) = components(left), (c, d) = components(right)
        let l = a.multipliedFullWidth(by: d), r = c.multipliedFullWidth(by: b)
        return l.high != r.high ? l.high < r.high : l.low < r.low
    }

    /// Scale rational coefficients by a positive common denominator when safe.
    static func integerPrescreenCoefficients(_ values: [String]) -> [Int64]? {
        var fractions: [(Int64, Int64)] = []
        var common: Int64 = 1
        for value in values {
            let parts = value.split(separator: "/", omittingEmptySubsequences: false)
            guard (1...2).contains(parts.count), let numerator = Int64(parts[0]),
                  let denominator = parts.count == 2 ? Int64(parts[1]) : 1, denominator > 0 else { return nil }
            var a = common, b = denominator
            while b != 0 { (a, b) = (b, a % b) }
            let lcm = (common / a).multipliedReportingOverflow(by: denominator)
            guard !lcm.overflow, lcm.partialValue > 0 else { return nil }
            common = lcm.partialValue
            fractions.append((numerator, denominator))
        }
        var result: [Int64] = []
        for (numerator, denominator) in fractions {
            let scaled = numerator.multipliedReportingOverflow(by: common / denominator)
            guard !scaled.overflow else { return nil }
            result.append(scaled.partialValue)
        }
        return result
    }

    public static func compile(_ snapshot: EditorSnapshot) throws -> Self {
        let indices = snapshot.expression.indices.filter { snapshot.expression[$0] == .operatorSymbol("=") }
        guard indices.count == 1, let equal = indices.first else { throw ExactCalculation.Failure.unsupported }
        func closed(_ nodes: [FormulaNode], depth: Int = 0) -> Bool {
            guard depth < 32 else { return false }
            return nodes.allSatisfy { node in
                switch node {
                case let .paren(content, close): return close == .real && closed(content, depth: depth + 1)
                case let .fraction(top, bottom), let .power(top, bottom): return closed(top, depth: depth + 1) && closed(bottom, depth: depth + 1)
                default: return true
                }
            }
        }
        guard closed(snapshot.expression) else { throw ExactCalculation.Failure.unsupported }
        let left = try PolynomialIntegral.coefficients(for: EditorSnapshot(expression: Array(snapshot.expression[..<equal]), cursor: Cursor()))
        let right = try PolynomialIntegral.coefficients(for: EditorSnapshot(expression: Array(snapshot.expression.dropFirst(equal + 1)), cursor: Cursor()))
        var coefficients: [String] = []
        for degree in 0..<max(left.count, right.count) {
            coefficients.append(try calculate(degree < left.count ? left[degree] : "0", "-", degree < right.count ? right[degree] : "0"))
        }
        guard coefficients.count >= 4, coefficients[3] != "0", coefficients.dropFirst(4).allSatisfy({ $0 == "0" }) else { throw ExactCalculation.Failure.unsupported }
        let (c, b, a, leading) = (coefficients[0], coefficients[1], coefficients[2], coefficients[3])
        let integerCoefficients = integerPrescreenCoefficients([leading, a, b, c])
        var candidates: [(Int64, Int64)] = [(0, 1)]
        for number in Int64(1)...100 {
            candidates.append((number, 1))
            candidates.append((-number, 1))
        }
        func gcd(_ lhs: Int64, _ rhs: Int64) -> Int64 { var a = lhs, b = rhs; while b != 0 { (a, b) = (b, a % b) }; return a }
        for denominator in Int64(2)...10 {
            for numerator in Int64(1)...10 where gcd(numerator, denominator) == 1 {
                candidates.append((numerator, denominator))
                candidates.append((-numerator, denominator))
            }
        }
        for (index, candidate) in candidates.enumerated() {
            if index.isMultiple(of: 16) { try Task<Never, Never>.checkCancellation() }
            let (numerator, denominator) = candidate
            if let integerCoefficients {
                var value = integerCoefficients[0]
                var overflow = false
                var power: Int64 = 1
                for coefficient in integerCoefficients.dropFirst() {
                    power *= denominator
                    let product = value.multipliedReportingOverflow(by: numerator)
                    let scaled = coefficient.multipliedReportingOverflow(by: power)
                    let sum = product.partialValue.addingReportingOverflow(scaled.partialValue)
                    if product.overflow || scaled.overflow || sum.overflow { overflow = true; break }
                    value = sum.partialValue
                }
                if !overflow && value != 0 { continue }
            }
            let root = denominator == 1 ? String(numerator) : "\(numerator)/\(denominator)"
            do {
                let q1 = try calculate(a, "+", calculate(leading, "*", root))
                let q0 = try calculate(b, "+", calculate(q1, "*", root))
                guard try calculate(c, "+", calculate(q0, "*", root)) == "0" else { continue }
                let x = FormulaNode.variable("x")
                let quotient: [FormulaNode] = [operand(leading), .power([x], [.number("2")]), .operatorSymbol("+"), operand(q1), x, .operatorSymbol("+"), operand(q0), .operatorSymbol("="), .number("0")]
                let quadratic = try QuadraticEquationRequest.compile(EditorSnapshot(expression: quotient, cursor: Cursor()))
                let expression = "((\(leading))*x**3+(\(a))*x**2+(\(b))*x+(\(c)))"
                func explanation(_ roots: [String]) -> [String] {
                    ["移项并合并同类项，得到 (\(leading))x³ + (\(a))x² + (\(b))x + (\(c)) = 0。",
                     "将 x = \(root) 代入左边，余数为 0，因此 (x − (\(root))) 是一个因式。",
                     "精确除法得到 (x − (\(root)))((\(leading))x² + (\(q1))x + (\(q0))) = 0。",
                     "因此 x = \(root)，或二次因式等于 0。"]
                    + quadratic.steps.map { "对二次因式：" + $0 }
                    + ["合并并去除重复根，得到 x = \(roots.joined(separator: ", "))。"]
                }
                if quadratic.roots.allSatisfy(CalculationVariableStore.validExactValue) {
                    let allRoots = Array(Set(quadratic.roots + [root])).sorted(by: lessThan)
                    return Self(expression: expression, roots: allRoots, steps: explanation(allRoots), radicalQuotient: nil, rationalFactor: nil)
                }
                guard quadratic.radicalDecimalMagnitude != nil, quadratic.roots.count == 2, q1 == "0" else { throw ExactCalculation.Failure.unsupported }
                let ratio = try calculate(calculate("0", "-", q0), "/", leading)
                let comparison = try calculate(calculate(root, "*", root), "-", ratio)
                let rootOutside = !comparison.hasPrefix("-")
                let negative = quadratic.roots[0], positive = quadratic.roots[1]
                let sorted: [String]
                if numerator < 0 && rootOutside { sorted = [root, negative, positive] }
                else if numerator > 0 && rootOutside { sorted = [negative, positive, root] }
                else { sorted = [negative, root, positive] }
                return Self(expression: expression, roots: sorted, steps: explanation(sorted), radicalQuotient: quadratic, rationalFactor: root)
            } catch is CancellationError { throw CancellationError() }
            catch { continue }
        }
        throw ExactCalculation.Failure.unsupported
    }

    public func verifiedResult(roots actual: [String]) throws -> String {
        if let quadratic = radicalQuotient, let factor = rationalFactor {
            guard actual.count == 3 else { throw ExactCalculation.Failure.unsupported }
            let matching = actual.indices.filter { index in
                CalculationVariableStore.validExactValue(actual[index]) && (try? Self.calculate(actual[index], "+", "0")) == factor
            }
            guard matching.count == 1, let factorIndex = matching.first else { throw ExactCalculation.Failure.unsupported }
            let remaining = actual.indices.filter { $0 != factorIndex }.map { actual[$0] }
            _ = try quadratic.verifiedResult(roots: remaining)
            return "x = " + roots.joined(separator: ", ")
        }
        guard actual.count == roots.count, actual.allSatisfy(CalculationVariableStore.validExactValue) else { throw ExactCalculation.Failure.unsupported }
        let normalized = try actual.map { try Self.calculate($0, "+", "0") }
        guard Set(normalized) == Set(roots), Set(normalized).count == actual.count else { throw ExactCalculation.Failure.unsupported }
        return "x = " + roots.joined(separator: ", ")
    }
}
