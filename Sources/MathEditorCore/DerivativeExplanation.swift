/// Verified, deliberately narrow explanations for basic derivatives.
public enum DerivativeExplanation {
    public static func steps(for snapshot: EditorSnapshot, kernelResult: String) -> [String]? {
        guard snapshot.expression.count == 1,
              case let .derivative(variable, body) = snapshot.expression[0], variable == "x",
              body.count == 1, (try? SymbolicDerivativeRequest.compile(snapshot)) != nil else { return nil }
        switch body[0] {
        case .variable("x"):
            guard kernelResult == "1" else { return nil }
            return ["自变量对自身求导：dx/dx = 1。", "因此导数为 1。"]
        case .number, .variable("e"), .variable("pi"), .variable("π"):
            guard kernelResult == "0" else { return nil }
            return ["被求导的量不随 x 变化，是常数。", "常数的导数为 0。"]
        default: break
        }
        guard case let .power(base, exponent) = body[0],
              base == [.variable("x")], exponent.count == 1,
              case let .number(text) = exponent[0], !text.isEmpty,
              text.utf8.count <= 2, text.utf8.allSatisfy({ (48...57).contains($0) }),
              let power = Int(text), (1...16).contains(power) else { return nil }
        let expected = power == 1 ? "1" : power == 2 ? "2*x" : "\(power)*x**\(power - 1)"
        guard kernelResult == expected else { return nil }
        let final = power == 1 ? "1" : power == 2 ? "2x" : "\(power)x^(\(power - 1))"
        return ["使用幂函数求导公式：(xⁿ)′ = n·xⁿ⁻¹。",
                "代入 n = \(power)：(x^\(power))′ = \(power)·x^(\(power)−1)。",
                "化简得到：\(final)。"]
    }
}
