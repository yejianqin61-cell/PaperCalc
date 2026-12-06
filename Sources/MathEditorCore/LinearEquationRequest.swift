/// A bounded linear equation, checked against both the native root and exact substitution.
public struct LinearEquationRequest: Sendable {
    public let expression: String
    public let root: String
    public let steps: [String]

    fileprivate static func magnitude(_ text: String) -> Int? {
        guard (1...2).contains(text.utf8.count), text.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
        return Int(text)
    }

    public static func compile(_ snapshot: EditorSnapshot) throws -> Self {
        var nodes = snapshot.expression[...]
        var sign = 1
        if nodes.first == .operatorSymbol("-") { sign = -1; nodes = nodes.dropFirst() }
        var magnitude = 1
        if let first = nodes.first, case let .number(text) = first {
            guard let parsed = Self.magnitude(text), (1...99).contains(parsed) else { throw ExactCalculation.Failure.unsupported }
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
        guard nodes.count == 1, let last = nodes.first, case let .number(rightText) = last,
              let rightMagnitude = Self.magnitude(rightText) else { throw ExactCalculation.Failure.unsupported }
        let c = rightSign * rightMagnitude
        let numerator = c - b
        func integer(_ value: Int) -> [FormulaNode] {
            value < 0 ? [.operatorSymbol("-"), .number(String(-value))] : [.number(String(value))]
        }
        let fraction = FormulaNode.fraction(integer(numerator), integer(a))
        let root = try ExactCalculation.evaluate(EditorSnapshot(expression: [fraction], cursor: Cursor()))
        let expression = "((\(a)*x)+(\(b))-(\(c)))"
        let rootParts = root.split(separator: "/")
        let rootNumerator = Int(rootParts[0])!
        let rootDenominator = rootParts.count == 2 ? Int(rootParts[1])! : 1
        guard a * rootNumerator + b * rootDenominator == c * rootDenominator else { throw ExactCalculation.Failure.undefined }
        let firstStep = hasConstant ? "两边减去 \(b)，得到 \(a)x = \(numerator)。" : "方程已整理为 \(a)x = \(c)。"
        let steps = [firstStep,
                     "因为 \(a) ≠ 0，两边除以 \(a)，得到 x = \(root)。",
                     "将 x = \(root) 代回原方程，两边均为 \(c)。"]
        return Self(expression: expression, root: root, steps: steps)
    }

    public func verifiedResult(roots: [String]) throws -> String {
        guard roots == [root] else { throw ExactCalculation.Failure.unsupported }
        return "x = \(root)"
    }
}

/// Classifies the supported zero-coefficient forms without dividing by zero.
public struct DegenerateLinearEquation: Sendable {
    public let result: String
    public let steps: [String]

    public static func classify(_ snapshot: EditorSnapshot) throws -> Self {
        var replacement = snapshot
        let coefficientIndex = replacement.expression.first == .operatorSymbol("-") ? 1 : 0
        guard replacement.expression.indices.contains(coefficientIndex),
              case let .number(text) = replacement.expression[coefficientIndex],
              LinearEquationRequest.magnitude(text) == 0 else { throw ExactCalculation.Failure.unsupported }
        replacement.expression[coefficientIndex] = .number("1")
        let nonzero = try LinearEquationRequest.compile(replacement)
        // The synthetic equation has coefficient ±1; its zero root means c − b = 0.
        let equalConstants = nonzero.root == "0"
        return Self(result: equalConstants ? "无穷多解" : "无解",
                    steps: ["因为 0·x = 0，方程不再含有未知数。",
                            equalConstants ? "两边常数相等，等式对所有实数成立。" : "两边常数不相等，等式对任何实数都不成立。",
                            equalConstants ? "因此有无穷多解。" : "因此无解。"])
    }
}
