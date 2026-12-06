import MathEditorCore

public struct UnitConversionModel {
    public private(set) var category: ExactUnitConversion.Category = .length
    public private(set) var from: ExactUnitConversion.Unit = .metre
    public private(set) var to: ExactUnitConversion.Unit = .centimetre
    public private(set) var input = ""
    public private(set) var result: String?
    public private(set) var error: String?
    public var units: [ExactUnitConversion.Unit] { ExactUnitConversion.Unit.allCases.filter { $0.category == category } }
    public init() {}
    private mutating func invalidate() { result = nil; error = nil }
    public mutating func setCategory(_ value: ExactUnitConversion.Category) {
        category = value
        switch value {
        case .length: from = .metre; to = .centimetre
        case .temperature: from = .celsius; to = .fahrenheit
        }
        invalidate()
    }
    public mutating func setFrom(_ value: ExactUnitConversion.Unit) { guard value.category == category else { return }; from = value; invalidate() }
    public mutating func setTo(_ value: ExactUnitConversion.Unit) { guard value.category == category else { return }; to = value; invalidate() }
    public mutating func setInput(_ value: String) { input = value; invalidate() }
    public mutating func swapUnits() { (from, to) = (to, from); invalidate() }
    public mutating func calculate() {
        invalidate()
        do { result = try ExactUnitConversion.convert(input, from: from, to: to) }
        catch ExactUnitConversion.Failure.belowAbsoluteZero { error = "温度不能低于绝对零度" }
        catch LinearSystemSolver.Failure.invalidInput { error = "请输入整数、小数或分数，分母不能为零" }
        catch { self.error = "计算超出支持范围" }
    }
}
