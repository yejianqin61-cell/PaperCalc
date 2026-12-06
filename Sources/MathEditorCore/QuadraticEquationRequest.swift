/// A bounded quadratic equation with exactly verifiable rational or selected radical roots.
public struct QuadraticEquationRequest: Sendable {
    public let expression: String
    public let roots: [String]
    public let steps: [String]
    private let alternateRoots: [String]?
    private let radicalSquare: String?

    /// Unrounded decimal magnitude with sufficient guard digits for display precision.
    public var radicalDecimalMagnitude: String? {
        guard let square = radicalSquare else { return nil }
        let parts = square.split(separator: "/")
        guard let numerator = Int(parts[0]), let denominator = parts.count == 2 ? Int(parts[1]) : 1 else { return nil }
        return BoundedSquareRootDecimal.digits(numerator: numerator, denominator: denominator)
    }

    private static func operand(_ text: String) -> FormulaNode {
        let negative = text.hasPrefix("-")
        let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
        let node: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), node] : [node], close: .real)
    }
    private static func calculate(_ lhs: String, _ operation: String, _ rhs: String) throws -> String {
        try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(lhs), .operatorSymbol(operation), operand(rhs)], cursor: Cursor()))
    }

    /// Compare exact rational roots using full-width products, without overflow or rounding.
    private static func lessThan(_ lhs: String, _ rhs: String) -> Bool {
        func components(_ value: String) -> (Int64, Int64) {
            let parts = value.split(separator: "/")
            return (Int64(parts[0])!, parts.count == 2 ? Int64(parts[1])! : 1)
        }
        let (leftNumerator, leftDenominator) = components(lhs)
        let (rightNumerator, rightDenominator) = components(rhs)
        let left = leftNumerator.multipliedFullWidth(by: rightDenominator)
        let right = rightNumerator.multipliedFullWidth(by: leftDenominator)
        return left.high != right.high ? left.high < right.high : left.low < right.low
    }

    /// Check a restricted product of rational and square-root factors exactly.
    private static func radicalCertificate(_ text: String) -> (negative: Bool, square: String)? {
        guard text.utf8.count <= 256 else { return nil }
        let factors = text.split(separator: "*", omittingEmptySubsequences: false)
        guard !factors.isEmpty, factors.count <= 16 else { return nil }
        var negative = false, hasRadical = false, square = "1"
        for part in factors {
            var token = String(part)
            if token.hasPrefix("("), token.hasSuffix(")") { token = String(token.dropFirst().dropLast()) }
            if token.hasPrefix("-") { negative.toggle(); token.removeFirst() }
            if token.hasPrefix("sqrt("), token.hasSuffix(")") {
                let value = String(token.dropFirst(5).dropLast())
                guard !value.isEmpty, value.utf8.allSatisfy({ (48...57).contains($0) }),
                      let n = Int(value), (1...1000).contains(n),
                      let product = try? calculate(square, "*", String(n)) else { return nil }
                square = product
                hasRadical = true
            } else {
                guard CalculationVariableStore.validExactValue(token),
                      let factorSquare = try? calculate(token, "*", token),
                      let product = try? calculate(square, "*", factorSquare) else { return nil }
                square = product
            }
        }
        return hasRadical ? (negative, square) : nil
    }

    public static func compile(_ snapshot: EditorSnapshot) throws -> Self {
        let equals = snapshot.expression.indices.filter { snapshot.expression[$0] == .operatorSymbol("=") }
        guard equals.count == 1, let equal = equals.first else { throw ExactCalculation.Failure.unsupported }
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
        guard coefficients.count >= 3, coefficients[2] != "0", coefficients.dropFirst(3).allSatisfy({ $0 == "0" }) else { throw ExactCalculation.Failure.unsupported }
        let (c, b, a) = (coefficients[0], coefficients[1], coefficients[2])
        let discriminant = try calculate(calculate(b, "*", b), "-", calculate(calculate("4", "*", a), "*", c))
        var roots: [String] = []
        var alternateRoots: [String]?
        var radicalSquare: String?
        if discriminant.hasPrefix("-") {
            roots = []
        } else {
            do {
                let squareRoot = try ExactCalculation.evaluate(EditorSnapshot(expression: [.radical(index: nil, radicand: [operand(discriminant)])], cursor: Cursor()))
                let denominator = try calculate("2", "*", a)
                let negativeB = try calculate("0", "-", b)
                let first = try calculate(calculate(negativeB, "-", squareRoot), "/", denominator)
                let second = try calculate(calculate(negativeB, "+", squareRoot), "/", denominator)
                roots = Array(Set([first, second])).sorted(by: lessThan)
                for root in roots {
                    let residual = try calculate(calculate(calculate(a, "*", root), "+", b), "*", root)
                    guard try calculate(residual, "+", c) == "0" else { throw ExactCalculation.Failure.undefined }
                }
            } catch ExactCalculation.Failure.unsupported {
                // For ax²+c=0, prove x²=p/q and extract square factors from p*q.
                guard b == "0" else { throw ExactCalculation.Failure.unsupported }
                let ratio = try calculate(calculate("0", "-", c), "/", a)
                let parts = ratio.split(separator: "/")
                guard let p = Int(parts[0]), let q = parts.count == 2 ? Int(parts[1]) : 1,
                      p > 0, q > 0, p <= 1000, q <= 1000, p * q <= 1000 else { throw ExactCalculation.Failure.unsupported }
                let n = p * q
                var radicand = n, outside = 1, factor = 2
                while factor * factor <= radicand {
                    while radicand.isMultiple(of: factor * factor) {
                        radicand /= factor * factor
                        outside *= factor
                    }
                    factor += 1
                }
                guard radicand > 1, outside * outside * radicand == n,
                      try calculate(calculate(a, "*", ratio), "+", c) == "0" else { throw ExactCalculation.Failure.undefined }
                func gcd(_ x: Int, _ y: Int) -> Int { var a = x, b = y; while b != 0 { (a, b) = (b, a % b) }; return a }
                let divisor = gcd(outside, q), numerator = outside / divisor, denominator = q / divisor
                let coefficient = denominator == 1 ? (numerator == 1 ? "" : "\(numerator)*") : "\(numerator)/\(denominator)*"
                let magnitude = coefficient + "sqrt(\(radicand))"
                roots = ["-" + magnitude, magnitude]
                radicalSquare = ratio
                if q == 1, outside != 1 { alternateRoots = ["-sqrt(\(n))", "sqrt(\(n))"] }
            }
        }
        let expression = "((\(a))*x**2+(\(b))*x+(\(c)))"
        var steps = ["移项并合并同类项，得到 (\(a))x² + (\(b))x + (\(c)) = 0。",
                     "判别式 Δ = b² − 4ac = \(discriminant)。"]
        if roots.isEmpty {
            steps.append("因为 Δ < 0，所以方程没有实数解。")
        } else if let square = radicalSquare {
            steps.append("因为一次项为零，移项并除以二次项系数，得到 x² = \(square)。")
            steps.append("开平方并提取平方因子，得到 x = \(roots.joined(separator: ", "))。")
            steps.append("两个根的平方均为 \(square)，代入化简后的方程：(\(a)) × (\(square)) + (\(c)) = 0。")
        } else {
            let result = roots.joined(separator: ", ")
            steps.append(roots.count == 1 ? "因为 Δ = 0，得到唯一实根 x = \(result)。" : "因为 Δ > 0，由求根公式得到 x = \(result)。")
            steps.append("将所得根分别代回原方程，两边相等。")
        }
        return Self(expression: expression, roots: roots, steps: steps, alternateRoots: alternateRoots, radicalSquare: radicalSquare)
    }

    public func verifiedResult(roots actual: [String]) throws -> String {
        guard actual.count == roots.count else { throw ExactCalculation.Failure.unsupported }
        let exactMatch = Set(actual) == Set(roots) || alternateRoots.map({ Set(actual) == Set($0) }) == true
        let certificates = actual.compactMap(Self.radicalCertificate)
        let radicalMatch = radicalSquare != nil && certificates.count == 2 &&
            certificates.allSatisfy { $0.square == radicalSquare } &&
            certificates.filter { $0.negative }.count == 1
        guard exactMatch || radicalMatch else { throw ExactCalculation.Failure.unsupported }
        return roots.isEmpty ? "无实数解" : "x = " + roots.joined(separator: ", ")
    }
}
