import MathEditorCore

public struct NumericLogEquationModel {
    public let equation: NumericLogEquation
    public private(set) var lower: String
    public private(set) var upper: String
    public private(set) var result: String?
    public init(equation: NumericLogEquation, lower: String = "", upper: String = "") {
        self.equation = equation; self.lower = lower; self.upper = upper
    }
    public mutating func setLower(_ text: String) { lower = text; result = nil }
    public mutating func setUpper(_ text: String) { upper = text; result = nil }
    public mutating func solve() {
        guard let a = NumericSearchPresentation.endpoint(lower), let b = NumericSearchPresentation.endpoint(upper) else {
            result = "请输入有效的区间端点"; return
        }
        let outcome = equation.solve(lower: a, upper: b)
        if outcome != .invalidInput && (equation.isExactDomainViolation(endpoint: lower) || equation.isExactDomainViolation(endpoint: upper)) {
            result = "区间包含对数未定义的值"
            return
        }
        switch outcome {
        case let .root(value, _):
            result = NumericSearchPresentation.root(value, lower: a, upper: b) { equation.residual(at: $0) }
                ?? "无法以当前数值精度可靠显示结果"
        case .noRealRoots: result = "无实数解"
        case .notBracketed: result = "未找到夹逼区间，无法判断是否有解"
        case .nonFiniteValue: result = "区间包含对数未定义的值"
        case .notConverged: result = "在此区间内未收敛，或数值精度不足"
        case .invalidInput: result = "区间无效：下限须小于上限，端点和表达式值的绝对值不超过 1000000"
        }
    }
}
