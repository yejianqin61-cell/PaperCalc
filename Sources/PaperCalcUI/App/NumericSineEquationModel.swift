import Foundation
import MathEditorCore

/// Input and result state for a single bounded sine-equation search.
public struct NumericSineEquationModel {
    public let equation: NumericTrigonometricEquation
    public private(set) var lower = ""
    public private(set) var upper = ""
    public private(set) var result: String?

    public init(equation: NumericTrigonometricEquation) { self.equation = equation }
    public init(equation: NumericSineEquation) { self.equation = equation.trigonometricEquation }
    public mutating func setLower(_ text: String) { lower = text; result = nil }
    public mutating func setUpper(_ text: String) { upper = text; result = nil }

    public mutating func solve() {
        guard let a = Double(lower.trimmingCharacters(in: .whitespacesAndNewlines)),
              let b = Double(upper.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            result = "请输入有效的区间端点"
            return
        }
        switch equation.solve(lower: a, upper: b) {
        case let .root(value, _):
            result = "x ≈ " + String(format: "%.12g", locale: Locale(identifier: "en_US_POSIX"), value == 0 ? 0 : value)
        case .notBracketed: result = "区间两端未形成夹逼，无法判断是否有解"
        case .nonFiniteValue: result = "计算中出现非有限值"
        case .notConverged: result = "在此区间内未收敛"
        case .invalidInput: result = "区间无效：下限须小于上限，端点及函数参数绝对值不超过 1000000"
        }
    }
}
