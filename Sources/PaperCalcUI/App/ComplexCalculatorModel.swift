import MathEditorCore

public struct ComplexCalculatorModel {
    public enum Operation: String, CaseIterable, Sendable { case add = "A + B", multiply = "A × B", divide = "A ÷ B", squareRoot = "√实数" }
    public enum Field: String, CaseIterable, Sendable { case realA, imaginaryA, realB, imaginaryB }
    public private(set) var operation: Operation = .add
    public private(set) var values: [Field: String] = [:]
    public private(set) var invalidField: Field?
    public private(set) var result: String?
    public private(set) var error: String?
    public init() {}
    private mutating func invalidate() { invalidField = nil; result = nil; error = nil }
    public func value(_ field: Field) -> String { values[field] ?? "" }
    public mutating func setValue(_ value: String, field: Field) { values[field] = value; invalidate() }
    public mutating func setOperation(_ value: Operation) { operation = value; invalidate() }
    public mutating func calculate() {
        invalidate()
        for field in operation == .squareRoot ? [Field.realA] : Field.allCases {
            do { _ = try LinearSystemSolver.normalizedCoefficient(value(field)) }
            catch {
                invalidField = field
                self.error = (error as? LinearSystemSolver.Failure) == .invalidInput ? "请输入整数、小数或分数，分母不能为零" : "此数值超出支持范围"
                return
            }
        }
        do {
            if operation == .squareRoot {
                result = try ExactComplex.principalSquareRoot(ofReal: value(.realA)).formatted
                return
            }
            let a = try ExactComplex(real: value(.realA), imaginary: value(.imaginaryA))
            let b = try ExactComplex(real: value(.realB), imaginary: value(.imaginaryB))
            let answer: ExactComplex
            switch operation {
            case .add: answer = try a.adding(b)
            case .multiply: answer = try a.multiplied(by: b)
            case .divide: answer = try a.divided(by: b)
            case .squareRoot: return
            }
            result = answer.formatted
        } catch ExactComplex.Failure.divisionByZero { error = "复数除数不能为零" }
        catch ExactCalculation.Failure.unsupported { error = "暂不支持非完全平方根" }
        catch { self.error = "计算超出支持范围" }
    }
}
