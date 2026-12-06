import Foundation
import MathEditorCore

/// Input and result state for a single bounded sine-equation search.
public struct NumericSineEquationModel {
    public let equation: NumericTrigonometricEquation
    public private(set) var lower = ""
    public private(set) var upper = ""
    public private(set) var result: String?

    public init(equation: NumericTrigonometricEquation, lower: String = "", upper: String = "") {
        self.equation = equation
        self.lower = lower
        self.upper = upper
    }
    public init(equation: NumericSineEquation) { self.equation = equation.trigonometricEquation }
    public mutating func setLower(_ text: String) { lower = text; result = nil }
    public mutating func setUpper(_ text: String) { upper = text; result = nil }

    private func endpoint(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let value = Double(trimmed) { return value }
        guard let exact = try? LinearSystemSolver.normalizedCoefficient(trimmed) else { return nil }
        let parts = exact.split(separator: "/")
        guard let numerator = Double(parts[0]), let denominator = parts.count == 2 ? Double(parts[1]) : 1,
              denominator != 0 else { return nil }
        let value = numerator / denominator
        return value.isFinite ? value : nil
    }

    public mutating func solve() {
        guard let a = endpoint(lower), let b = endpoint(upper) else {
            result = "请输入有效的区间端点"
            return
        }
        switch equation.solve(lower: a, upper: b) {
        case let .root(value, _):
            let locale = Locale(identifier: "en_US_POSIX")
            for precision in 12...17 {
                let text = String(format: "%.*g", locale: locale, precision, value == 0 ? 0 : value)
                guard let displayed = Double(text), displayed >= a, displayed <= b,
                      abs(displayed - value) <= 1e-10,
                      let residual = equation.residual(at: displayed), residual <= 1e-10 else { continue }
                result = "x ≈ " + text
                return
            }
            result = "无法以当前数值精度可靠显示结果"
        case .noRealRoots: result = "无实数解"
        case .notBracketed: result = "未找到夹逼区间，无法判断是否有解"
        case .nonFiniteValue: result = "计算中出现非有限值"
        case .notConverged: result = "在此区间内未收敛"
        case .invalidInput: result = "区间无效：下限须小于上限，端点和表达式值的绝对值不超过 1000000"
        }
    }
}
