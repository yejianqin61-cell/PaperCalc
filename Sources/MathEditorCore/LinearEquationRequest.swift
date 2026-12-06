/// A bounded linear equation, checked against both the native root and exact substitution.
public struct LinearEquationRequest: Sendable {
    public let expression: String
    public let root: String
    public let steps: [String]

    fileprivate static func magnitude(_ text: String) -> Int? {
        guard (1...2).contains(text.utf8.count), text.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
        return Int(text)
    }

    /// Convert an all-literal equation with tenths to an equivalent integer equation.
    fileprivate static func normalizedTenths(_ snapshot: EditorSnapshot) -> EditorSnapshot? {
        guard snapshot.expression.contains(where: { if case let .number(text) = $0 { return text.contains(".") }; return false }) else { return nil }
        var nodes: [FormulaNode] = []
        for (index, node) in snapshot.expression.enumerated() {
            if node == .variable("x") {
                let previous = index > 0 ? snapshot.expression[index - 1] : nil
                let beforeMultiply = index > 1 ? snapshot.expression[index - 2] : nil
                let hasCoefficient: Bool
                if case .number = previous { hasCoefficient = true }
                else if previous == .operatorSymbol("*"), case .number = beforeMultiply { hasCoefficient = true }
                else { hasCoefficient = false }
                if !hasCoefficient { nodes.append(.number("10")) }
                nodes.append(node)
                continue
            }
            guard case let .number(text) = node else { nodes.append(node); continue }
            let parts = text.split(separator: ".", omittingEmptySubsequences: false)
            guard (1...2).contains(parts.count), parts[0].utf8.count <= 1,
                  parts[0].utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
            let whole = parts[0].isEmpty ? 0 : Int(parts[0])!
            var tenths = 0
            if parts.count == 2 {
                guard parts[1].utf8.count == 1, let digit = parts[1].utf8.first, (48...57).contains(digit) else { return nil }
                tenths = Int(digit - 48)
            } else if parts[0].isEmpty { return nil }
            nodes.append(.number(String(whole * 10 + tenths)))
        }
        return EditorSnapshot(expression: nodes, cursor: snapshot.cursor)
    }

    /// Swap a scalar left side only when the right side visibly contains x.
    private static func scalarFirst(_ snapshot: EditorSnapshot) -> EditorSnapshot? {
        let positions = snapshot.expression.indices.filter { snapshot.expression[$0] == .operatorSymbol("=") }
        guard positions.count == 1, let equal = positions.first else { return nil }
        var left = snapshot.expression[..<equal]
        if left.first == .operatorSymbol("-") { left = left.dropFirst() }
        guard left.count == 1, let node = left.first, case let .number(text) = node, magnitude(text) != nil else { return nil }
        let right = snapshot.expression.dropFirst(equal + 1)
        guard right.contains(.variable("x")) else { return nil }
        return EditorSnapshot(expression: Array(right) + [.operatorSymbol("=")] + snapshot.expression[..<equal], cursor: snapshot.cursor)
    }

    /// Canonicalize only the explicit `constant ± coefficient*x` left-hand shape.
    private static func constantFirstLeft(_ snapshot: EditorSnapshot) -> EditorSnapshot? {
        let positions = snapshot.expression.indices.filter { snapshot.expression[$0] == .operatorSymbol("=") }
        guard positions.count == 1, let equal = positions.first else { return nil }
        var left = snapshot.expression[..<equal]
        var constantSign = 1
        if left.first == .operatorSymbol("-") { constantSign = -1; left = left.dropFirst() }
        guard let first = left.first, case let .number(text) = first, let constant = magnitude(text) else { return nil }
        left = left.dropFirst()
        guard let operation = left.first, operation == .operatorSymbol("+") || operation == .operatorSymbol("-") else { return nil }
        let coefficientSign = operation == .operatorSymbol("-") ? -1 : 1
        left = left.dropFirst()
        var coefficient = 1
        if let first = left.first, case let .number(text) = first {
            guard let value = magnitude(text) else { return nil }
            coefficient = value
            left = left.dropFirst()
            if left.first == .operatorSymbol("*") { left = left.dropFirst() }
        }
        guard left.count == 1, left.first == .variable("x") else { return nil }
        let sign: [FormulaNode] = coefficientSign < 0 ? [.operatorSymbol("-")] : []
        let canonical = sign + [.number(String(coefficient)), .variable("x"), .operatorSymbol(constantSign < 0 ? "-" : "+"), .number(String(constant))]
        return EditorSnapshot(expression: canonical + [.operatorSymbol("=")] + snapshot.expression.dropFirst(equal + 1), cursor: snapshot.cursor)
    }

    fileprivate static func coefficients(_ snapshot: EditorSnapshot) throws -> (a: Int, b: Int, d: Int, c: Int, hasConstant: Bool) {
        if let normalized = normalizedTenths(snapshot) { return try coefficients(normalized) }
        if let swapped = scalarFirst(snapshot) { return try coefficients(swapped) }
        if let canonical = constantFirstLeft(snapshot) { return try coefficients(canonical) }
        var nodes = snapshot.expression[...]
        var sign = 1
        if nodes.first == .operatorSymbol("-") { sign = -1; nodes = nodes.dropFirst() }
        var magnitude = 1
        if let first = nodes.first, case let .number(text) = first {
            guard let parsed = Self.magnitude(text) else { throw ExactCalculation.Failure.unsupported }
            magnitude = parsed
            nodes = nodes.dropFirst()
            if nodes.first == .operatorSymbol("*") { nodes = nodes.dropFirst() }
        }
        let a = sign * magnitude
        guard nodes.first == .variable("x") else { throw ExactCalculation.Failure.unsupported }
        nodes = nodes.dropFirst()
        var b = 0
        var hasConstant = false
        if let operation = nodes.first, operation == .operatorSymbol("+") || operation == .operatorSymbol("-") {
            nodes = nodes.dropFirst()
            guard let constantNode = nodes.first, case let .number(constantText) = constantNode,
                  let magnitudeB = Self.magnitude(constantText) else { throw ExactCalculation.Failure.unsupported }
            b = operation == .operatorSymbol("-") ? -magnitudeB : magnitudeB
            nodes = nodes.dropFirst()
            hasConstant = true
        }
        guard nodes.first == .operatorSymbol("=") else { throw ExactCalculation.Failure.unsupported }
        nodes = nodes.dropFirst()
        var rightSign = 1
        if nodes.first == .operatorSymbol("-") { rightSign = -1; nodes = nodes.dropFirst() }
        var rightMagnitude = 1
        var hasRightNumber = false
        if let first = nodes.first, case let .number(text) = first {
            guard let parsed = Self.magnitude(text) else { throw ExactCalculation.Failure.unsupported }
            rightMagnitude = parsed
            hasRightNumber = true
            nodes = nodes.dropFirst()
        }
        if nodes.first == .operatorSymbol("*"), hasRightNumber {
            nodes = nodes.dropFirst()
            guard nodes.first == .variable("x") else { throw ExactCalculation.Failure.unsupported }
        }
        var d = 0
        var c = 0
        if nodes.first == .variable("x") {
            d = rightSign * rightMagnitude
            nodes = nodes.dropFirst()
            if let operation = nodes.first, operation == .operatorSymbol("+") || operation == .operatorSymbol("-") {
                nodes = nodes.dropFirst()
                guard let next = nodes.first, case let .number(text) = next, let value = Self.magnitude(text) else { throw ExactCalculation.Failure.unsupported }
                c = operation == .operatorSymbol("-") ? -value : value
                nodes = nodes.dropFirst()
            }
        } else {
            guard hasRightNumber else { throw ExactCalculation.Failure.unsupported }
            c = rightSign * rightMagnitude
            if !nodes.isEmpty {
                guard let operation = nodes.first, operation == .operatorSymbol("+") || operation == .operatorSymbol("-") else { throw ExactCalculation.Failure.unsupported }
                let coefficientSign = operation == .operatorSymbol("-") ? -1 : 1
                nodes = nodes.dropFirst()
                var magnitude = 1
                var hasCoefficient = false
                if let first = nodes.first, case let .number(text) = first {
                    guard let value = Self.magnitude(text) else { throw ExactCalculation.Failure.unsupported }
                    magnitude = value
                    hasCoefficient = true
                    nodes = nodes.dropFirst()
                }
                if nodes.first == .operatorSymbol("*"), hasCoefficient { nodes = nodes.dropFirst() }
                guard nodes.first == .variable("x") else { throw ExactCalculation.Failure.unsupported }
                nodes = nodes.dropFirst()
                d = coefficientSign * magnitude
            }
        }
        guard nodes.isEmpty else { throw ExactCalculation.Failure.unsupported }
        return (a, b, d, c, hasConstant)
    }

    public static func compile(_ snapshot: EditorSnapshot) throws -> Self {
        let (a, b, d, c, hasConstant) = try coefficients(snapshot)
        let coefficient = a - d
        guard coefficient != 0 else { throw ExactCalculation.Failure.unsupported }
        let numerator = c - b
        func integer(_ value: Int) -> [FormulaNode] {
            value < 0 ? [.operatorSymbol("-"), .number(String(-value))] : [.number(String(value))]
        }
        let fraction = FormulaNode.fraction(integer(numerator), integer(coefficient))
        let root = try ExactCalculation.evaluate(EditorSnapshot(expression: [fraction], cursor: Cursor()))
        let expression = d == 0 ? "((\(a)*x)+(\(b))-(\(c)))" : "((\(a)*x)+(\(b))-((\(d)*x)+(\(c))))"
        let rootParts = root.split(separator: "/")
        let rootNumerator = Int(rootParts[0])!
        let rootDenominator = rootParts.count == 2 ? Int(rootParts[1])! : 1
        guard a * rootNumerator + b * rootDenominator == d * rootNumerator + c * rootDenominator else { throw ExactCalculation.Failure.undefined }
        let firstStep = d != 0 ? "两边减去 \(d)x 和 \(b)，得到 \(coefficient)x = \(numerator)。" :
            (hasConstant ? "两边减去 \(b)，得到 \(coefficient)x = \(numerator)。" : "方程已整理为 \(coefficient)x = \(c)。")
        var steps = [firstStep,
                     "因为 \(coefficient) ≠ 0，两边除以 \(coefficient)，得到 x = \(root)。",
                     "将 x = \(root) 代回原方程，两边相等。"]
        let normalized = normalizedTenths(snapshot)
        if scalarFirst(normalized ?? snapshot) != nil { steps.insert("交换等式左右两边，解集不变。", at: 0) }
        if normalized != nil { steps.insert("将等式两边同时乘以 10，得到等价整数方程。", at: 0) }
        return Self(expression: expression, root: root, steps: steps)
    }

    public func verifiedResult(roots: [String]) throws -> String {
        guard roots == [root] else { throw ExactCalculation.Failure.unsupported }
        return "x = \(root)"
    }
}

/// Classifies supported equations with equal coefficients without dividing by zero.
public struct DegenerateLinearEquation: Sendable {
    public let result: String
    public let steps: [String]

    public static func classify(_ snapshot: EditorSnapshot) throws -> Self {
        let (a, b, d, c, _) = try LinearEquationRequest.coefficients(snapshot)
        guard a == d else { throw ExactCalculation.Failure.unsupported }
        let equalConstants = b == c
        var steps = ["两边减去 \(a)x，得到 \(b) = \(c)。",
                     equalConstants ? "两边常数相等，等式对所有实数成立。" : "两边常数不相等，等式对任何实数都不成立。",
                     equalConstants ? "因此有无穷多解。" : "因此无解。"]
        if LinearEquationRequest.normalizedTenths(snapshot) != nil { steps.insert("将等式两边同时乘以 10，得到等价整数方程。", at: 0) }
        return Self(result: equalConstants ? "无穷多解" : "无解", steps: steps)
    }
}
