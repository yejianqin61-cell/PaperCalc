/// A bounded linear equation, checked against both the native root and exact substitution.
public struct LinearEquationRequest: Sendable {
    public let expression: String
    public let root: String
    public let steps: [String]

    public static func compile(_ snapshot: EditorSnapshot) throws -> Self {
        var nodes = snapshot.expression[...]
        var sign = 1
        if nodes.first == .operatorSymbol("-") { sign = -1; nodes = nodes.dropFirst() }
        var magnitude = 1
        if let first = nodes.first, case let .number(text) = first {
            guard text.utf8.count == 1, let parsed = Int(text), (1...9).contains(parsed) else { throw ExactCalculation.Failure.unsupported }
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
                  constantText.utf8.count == 1, let magnitudeB = Int(constantText), (0...9).contains(magnitudeB) else { throw ExactCalculation.Failure.unsupported }
            b = operation == .operatorSymbol("-") ? -magnitudeB : magnitudeB
            nodes = nodes.dropFirst()
            hasConstant = true
        }
        guard nodes.first == .operatorSymbol("=") else { throw ExactCalculation.Failure.unsupported }
        nodes = nodes.dropFirst()
        var rightSign = 1
        if nodes.first == .operatorSymbol("-") { rightSign = -1; nodes = nodes.dropFirst() }
        guard nodes.count == 1, let last = nodes.first, case let .number(rightText) = last,
              rightText.utf8.count == 1, let rightMagnitude = Int(rightText), (0...9).contains(rightMagnitude) else { throw ExactCalculation.Failure.unsupported }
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
