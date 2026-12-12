import MathEditorCore

public struct ComplexCalculatorModel: Sendable {
    public enum Operation: String, CaseIterable, Sendable { case add = "A + B", subtract = "A − B", multiply = "A × B", divide = "A ÷ B", squareRoot = "√实数", complexSquareRoot = "√复数 A" }
    public enum Field: String, CaseIterable, Sendable { case realA, imaginaryA, realB, imaginaryB }
    public private(set) var operation: Operation = .add
    public private(set) var values: [Field: String] = [:]
    public private(set) var invalidField: Field?
    public private(set) var result: String?
    public private(set) var error: String?
    public init() {}
    private mutating func invalidate() { invalidField = nil; result = nil; error = nil }
    public mutating func clearResult() { invalidate() }
    public func value(_ field: Field) -> String { values[field] ?? "" }
    public mutating func setValue(_ value: String, field: Field) { guard self.value(field) != value else { return }; values[field] = value; invalidate() }
    public mutating func setOperation(_ value: Operation) { guard operation != value else { return }; operation = value; invalidate() }
    public mutating func calculate() {
        invalidate()
        let requiredFields: [Field] = operation == .squareRoot ? [.realA] : operation == .complexSquareRoot ? [.realA, .imaginaryA] : Field.allCases
        for field in requiredFields {
            do { _ = try LinearSystemSolver.normalizedCoefficient(value(field)) }
            catch {
                invalidField = field
                self.error = (error as? LinearSystemSolver.Failure) == .invalidInput ? "请输入整数、小数或分数，分母不能为零" : "此数值超出支持范围"
                return
            }
        }
        do {
            if operation == .squareRoot {
                result = try ExactComplex.principalSquareRootText(ofReal: value(.realA))
                return
            }
            let a = try ExactComplex(real: value(.realA), imaginary: value(.imaginaryA))
            if operation == .complexSquareRoot { result = try a.principalSquareRoot().formatted; return }
            let b = try ExactComplex(real: value(.realB), imaginary: value(.imaginaryB))
            let answer: ExactComplex
            switch operation {
            case .add: answer = try a.adding(b)
            case .subtract: answer = try a.subtracting(b)
            case .multiply: answer = try a.multiplied(by: b)
            case .divide: answer = try a.divided(by: b)
            case .squareRoot, .complexSquareRoot: return
            }
            result = answer.formatted
        } catch ExactComplex.Failure.divisionByZero { error = "复数除数不能为零" }
        catch ExactCalculation.Failure.unsupported { error = "此根式暂不支持精确表示" }
        catch { self.error = "计算超出支持范围" }
    }
}
