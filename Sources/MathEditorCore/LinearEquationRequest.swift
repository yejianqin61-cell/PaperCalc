/// A bounded linear equation, checked against both the native root and exact substitution.
public struct LinearEquationRequest: Sendable {
    public let expression: String
    public let root: String
    public let steps: [String]

    fileprivate static func magnitude(_ text: String) -> Int? {
        guard (1...6).contains(text.utf8.count), text.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
        return Int(text)
    }

    /// Remove only parentheses enclosing an entire side, preserving precedence.
    fileprivate static func unwrappedSides(_ snapshot: EditorSnapshot) -> EditorSnapshot? {
        let equalPositions = snapshot.expression.indices.filter { snapshot.expression[$0] == .operatorSymbol("=") }
        guard equalPositions.count == 1, let equal = equalPositions.first else { return nil }
        func unwrap(_ side: [FormulaNode]) -> [FormulaNode] {
            var result = side
            for _ in 0..<32 {
                guard result.count == 1, case let .paren(content, .real) = result[0],
                      !content.isEmpty, !content.contains(.operatorSymbol("=")) else { break }
                result = content
            }
            if result.count == 1, case .paren(_, .real) = result[0] { return side }
            return result
        }
        let left = unwrap(Array(snapshot.expression[..<equal]))
        let right = unwrap(Array(snapshot.expression.dropFirst(equal + 1)))
        let nodes = left + [.operatorSymbol("=")] + right
        guard nodes != snapshot.expression else { return nil }
        return EditorSnapshot(expression: nodes, cursor: snapshot.cursor)
    }

    /// Scale supported decimal literals to an equivalent integer equation.
    fileprivate static func normalizedDecimals(_ snapshot: EditorSnapshot) -> (snapshot: EditorSnapshot, scale: Int)? {
        let literals = snapshot.expression.compactMap { node -> String? in
            if case let .number(text) = node { return text }
            return nil
        }
        guard literals.contains(where: { $0.contains(".") }) else { return nil }
        var fractionalDigits = 0
        for text in literals {
            let parts = text.split(separator: ".", omittingEmptySubsequences: false)
            guard (1...2).contains(parts.count), parts[0].utf8.count <= 4,
                  parts[0].utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
            if parts.count == 2 {
                guard (1...2).contains(parts[1].utf8.count),
                      parts[1].utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
                fractionalDigits = max(fractionalDigits, parts[1].utf8.count)
            } else if parts[0].isEmpty { return nil }
        }
        let scale = fractionalDigits == 2 ? 100 : 10
        var nodes: [FormulaNode] = []
        for (index, node) in snapshot.expression.enumerated() {
            if node == .variable("x") {
                let previous = index > 0 ? snapshot.expression[index - 1] : nil
                let beforeMultiply = index > 1 ? snapshot.expression[index - 2] : nil
                let hasCoefficient: Bool
                if case .number = previous { hasCoefficient = true }
                else if previous == .operatorSymbol("*"), case .number = beforeMultiply { hasCoefficient = true }
                else { hasCoefficient = false }
                if !hasCoefficient { nodes.append(.number(String(scale))) }
                nodes.append(node)
                continue
            }
            guard case let .number(text) = node else { nodes.append(node); continue }
            let parts = text.split(separator: ".", omittingEmptySubsequences: false)
            let whole = parts[0].isEmpty ? 0 : Int(parts[0])!
            let fraction = parts.count == 2 ? Int(parts[1])! * (parts[1].utf8.count == 1 ? scale / 10 : scale / 100) : 0
            nodes.append(.number(String(whole * scale + fraction)))
        }
        return (EditorSnapshot(expression: nodes, cursor: snapshot.cursor), scale)
    }

    /// Swap a scalar left side only when the right side visibly contains x.
    fileprivate static func scalarFirst(_ snapshot: EditorSnapshot) -> EditorSnapshot? {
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

    fileprivate static func coefficients(_ snapshot: EditorSnapshot, normalized: Bool = false) throws -> (a: Int, b: Int, d: Int, c: Int, hasConstant: Bool) {
        if !normalized, let unwrapped = unwrappedSides(snapshot) { return try coefficients(unwrapped) }
        if !normalized, let scaled = normalizedDecimals(snapshot) { return try coefficients(scaled.snapshot, normalized: true) }
        if !normalized {
            guard snapshot.expression.allSatisfy({ node in
                if case let .number(text) = node { return text.utf8.count <= 4 }
                return true
            }) else { throw ExactCalculation.Failure.unsupported }
        }
        if let swapped = scalarFirst(snapshot) { return try coefficients(swapped, normalized: normalized) }
        if let canonical = constantFirstLeft(snapshot) { return try coefficients(canonical, normalized: normalized) }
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

    private static func generalized(_ snapshot: EditorSnapshot) throws -> Self {
        let equation = try GeneralLinearEquation(snapshot)
        guard equation.coefficient != "0" else { throw ExactCalculation.Failure.unsupported }
        let root = try equation.calculate(equation.constant, "/", equation.coefficient)
        let left = try equation.calculate(try equation.calculate(equation.a, "*", root), "+", equation.b)
        let right = try equation.calculate(try equation.calculate(equation.d, "*", root), "+", equation.c)
        guard left == right else { throw ExactCalculation.Failure.undefined }
        let expression = "((\(equation.a))*x+(\(equation.b)))-((\(equation.d))*x+(\(equation.c)))"
        return Self(expression: expression, root: root, steps: [
            "展开并合并同类项，得到 (\(equation.coefficient))x = \(equation.constant)。",
            "两边除以非零系数，得到 x = \(root)。",
            "将 x = \(root) 代回原方程，两边相等。"
        ])
    }

    public static func compile(_ snapshot: EditorSnapshot) throws -> Self {
        let values: (a: Int, b: Int, d: Int, c: Int, hasConstant: Bool)
        do { values = try coefficients(snapshot) }
        catch ExactCalculation.Failure.unsupported { return try generalized(unwrappedSides(snapshot) ?? snapshot) }
        let (a, b, d, c, hasConstant) = values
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
        let unwrapped = unwrappedSides(snapshot) ?? snapshot
        let normalized = normalizedDecimals(unwrapped)
        if scalarFirst(normalized?.snapshot ?? unwrapped) != nil { steps.insert("交换等式左右两边，解集不变。", at: 0) }
        if let normalized { steps.insert("将等式两边同时乘以 \(normalized.scale)，得到等价整数方程。", at: 0) }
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
        let values: (a: Int, b: Int, d: Int, c: Int, hasConstant: Bool)
        do { values = try LinearEquationRequest.coefficients(snapshot) }
        catch ExactCalculation.Failure.unsupported {
            let equation = try GeneralLinearEquation(LinearEquationRequest.unwrappedSides(snapshot) ?? snapshot)
            guard equation.coefficient == "0" else { throw ExactCalculation.Failure.unsupported }
            let result = equation.constant == "0" ? "无穷多解" : "无解"
            return Self(result: result, steps: ["展开并合并同类项，得到 0x = \(equation.constant)。", "因此\(result)。"])
        }
        let (a, b, d, c, _) = values
        guard a == d else { throw ExactCalculation.Failure.unsupported }
        let equalConstants = b == c
        var steps = ["两边减去 \(a)x，得到 \(b) = \(c)。",
                     equalConstants ? "两边常数相等，等式对所有实数成立。" : "两边常数不相等，等式对任何实数都不成立。",
                     equalConstants ? "因此有无穷多解。" : "因此无解。"]
        let unwrapped = LinearEquationRequest.unwrappedSides(snapshot) ?? snapshot
        let normalized = LinearEquationRequest.normalizedDecimals(unwrapped)
        if LinearEquationRequest.scalarFirst(normalized?.snapshot ?? unwrapped) != nil {
            steps.insert("交换等式左右两边，解集不变。", at: 0)
        }
        if let normalized { steps.insert("将等式两边同时乘以 \(normalized.scale)，得到等价整数方程。", at: 0) }
        return Self(result: equalConstants ? "无穷多解" : "无解", steps: steps)
    }
}

/// A bounded exact linearization of both sides, used for compound expressions.
private struct GeneralLinearEquation {
    let a: String, b: String, d: String, c: String, coefficient: String, constant: String

    static func operand(_ text: String) -> FormulaNode {
        let negative = text.hasPrefix("-")
        let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
        let value: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), value] : [value], close: .real)
    }
    static func calculate(_ left: String, _ op: String, _ right: String) throws -> String {
        try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(left), .operatorSymbol(op), operand(right)], cursor: Cursor()))
    }
    func calculate(_ left: String, _ op: String, _ right: String) throws -> String {
        try Self.calculate(left, op, right)
    }
    init(_ snapshot: EditorSnapshot) throws {
        let equals = snapshot.expression.indices.filter { snapshot.expression[$0] == .operatorSymbol("=") }
        guard equals.count == 1, let equal = equals.first else { throw ExactCalculation.Failure.unsupported }
        func containsScaledGroup(_ nodes: [FormulaNode], depth: Int = 0) -> Bool {
            guard depth < 32 else { return false }
            for index in nodes.indices {
                switch nodes[index] {
                case let .paren(content, .real):
                    if index > 0, case .number = nodes[index - 1] { return true }
                    if index > 1, nodes[index - 1] == .operatorSymbol("*"), case .number = nodes[index - 2] { return true }
                    if containsScaledGroup(content, depth: depth + 1) { return true }
                case let .power(base, exponent):
                    if containsScaledGroup(base, depth: depth + 1) || containsScaledGroup(exponent, depth: depth + 1) { return true }
                default: break
                }
            }
            return false
        }
        func containsDivision(_ nodes: [FormulaNode], depth: Int = 0) -> Bool {
            guard depth < 32 else { return false }
            return nodes.contains { node in
                switch node {
                case .fraction, .operatorSymbol("/"): return true
                case let .paren(content, _): return containsDivision(content, depth: depth + 1)
                case let .power(base, exponent): return containsDivision(base, depth: depth + 1) || containsDivision(exponent, depth: depth + 1)
                default: return false
                }
            }
        }
        guard containsScaledGroup(snapshot.expression) || containsDivision(snapshot.expression) else { throw ExactCalculation.Failure.unsupported }
        func closed(_ nodes: [FormulaNode], depth: Int = 0) -> Bool {
            guard depth < 32 else { return false }
            return nodes.allSatisfy { node in
                switch node {
                case let .number(text):
                    let parts = text.split(separator: ".", omittingEmptySubsequences: false)
                    guard (1...2).contains(parts.count), parts[0].utf8.count <= 4,
                          parts.allSatisfy({ $0.utf8.allSatisfy { (48...57).contains($0) } }),
                          !parts[0].isEmpty || parts.count == 2 else { return false }
                    return parts.count == 1 || (1...2).contains(parts[1].utf8.count)
                case let .paren(content, close): return close == .real && closed(content, depth: depth + 1)
                case let .fraction(top, bottom), let .power(top, bottom): return closed(top, depth: depth + 1) && closed(bottom, depth: depth + 1)
                default: return true
                }
            }
        }
        guard closed(snapshot.expression) else { throw ExactCalculation.Failure.unsupported }
        let left = try PolynomialIntegral.coefficients(for: EditorSnapshot(expression: Array(snapshot.expression[..<equal]), cursor: Cursor()))
        let right = try PolynomialIntegral.coefficients(for: EditorSnapshot(expression: Array(snapshot.expression.dropFirst(equal + 1)), cursor: Cursor()))
        guard max(left.count, right.count) > 1,
              left.dropFirst(2).allSatisfy({ $0 == "0" }), right.dropFirst(2).allSatisfy({ $0 == "0" }) else { throw ExactCalculation.Failure.unsupported }
        a = left.count > 1 ? left[1] : "0"; b = left[0]
        d = right.count > 1 ? right[1] : "0"; c = right[0]
        coefficient = try Self.calculate(a, "-", d)
        constant = try Self.calculate(c, "-", b)
    }
}
