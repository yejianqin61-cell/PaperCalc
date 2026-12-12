import MathEditorCore

public struct VectorCalculatorModel: Sendable {
    public enum Operation: String, CaseIterable, Sendable { case add = "A + B", subtract = "A − B", scale = "c × A", magnitude = "|A|", normalize = "A 的单位向量", dot = "A · B", cross = "A × B" }
    public enum Vector: Sendable { case a, b }
    public struct Cell: Equatable, Sendable { public let vector: Vector; public let index: Int }
    public private(set) var dimension = 3
    public private(set) var operation: Operation = .dot
    public private(set) var scalar = ""
    public private(set) var a = Array(repeating: "", count: 3)
    public private(set) var b = Array(repeating: "", count: 3)
    public private(set) var result: String?
    public private(set) var error: String?
    public private(set) var invalidCell: Cell?
    private var drafts: [Int: (a: [String], b: [String])] = [:]
    public init() {}
    private mutating func invalidate() { result = nil; error = nil; invalidCell = nil }
    public mutating func clearResult() { invalidate() }
    public mutating func setDimension(_ value: Int) {
        guard (1...6).contains(value), value != dimension else { return }
        drafts[dimension] = (a, b)
        func resize(_ items: [String]) -> [String] { (0..<value).map { $0 < items.count ? items[$0] : "" } }
        if let saved = drafts[value] { a = saved.a; b = saved.b }
        else { a = resize(a); b = resize(b) }
        dimension = value
        invalidate()
    }
    public mutating func setOperation(_ value: Operation) { guard operation != value else { return }; operation = value; invalidate() }
    public mutating func setScalar(_ value: String) { guard scalar != value else { return }; scalar = value; invalidate() }
    public func value(_ vector: Vector, index: Int) -> String {
        let values = vector == .a ? a : b
        return values.indices.contains(index) ? values[index] : ""
    }
    public mutating func setValue(_ value: String, vector: Vector, index: Int) {
        guard (0..<dimension).contains(index) else { return }
        if vector == .a {
            guard a[index] != value else { return }
            a[index] = value
        } else {
            guard b[index] != value else { return }
            b[index] = value
        }
        invalidate()
    }
    public mutating func calculate() {
        invalidate()
        guard operation != .cross || dimension == 3 else { error = "叉积需要三维向量"; return }
        if operation == .scale {
            do { _ = try LinearSystemSolver.normalizedCoefficient(scalar) }
            catch {
                self.error = (error as? LinearSystemSolver.Failure) == .invalidInput ? "系数请输入整数、小数或分数，分母不能为零" : "系数超出支持范围"
                return
            }
        }
        let inputs: [(Vector, [String])] = operation == .scale || operation == .magnitude || operation == .normalize ? [(.a, a)] : [(.a, a), (.b, b)]
        for (vector, items) in inputs {
            for (index, input) in items.enumerated() {
                do { _ = try LinearSystemSolver.normalizedCoefficient(input) }
                catch {
                    invalidCell = Cell(vector: vector, index: index)
                    self.error = (error as? LinearSystemSolver.Failure) == .invalidInput ? "请输入整数、小数或分数，分母不能为零" : "此数值超出支持范围"
                    return
                }
            }
        }
        do {
            let first = try ExactVector(a)
            if operation == .scale { result = "(" + (try first.scaled(by: scalar)).values.joined(separator: ", ") + ")"; return }
            if operation == .magnitude { result = try first.magnitude(); return }
            if operation == .normalize { result = "(" + (try first.normalizedComponents()).joined(separator: ", ") + ")"; return }
            let second = try ExactVector(b)
            switch operation {
            case .add: result = "(" + (try first.adding(second)).values.joined(separator: ", ") + ")"
            case .subtract: result = "(" + (try first.subtracting(second)).values.joined(separator: ", ") + ")"
            case .dot: result = try first.dot(second)
            case .cross: result = "(" + (try first.cross(second)).values.joined(separator: ", ") + ")"
            case .scale, .magnitude, .normalize: return
            }
        } catch ExactVector.Failure.zeroMagnitude { self.error = "零向量没有单位方向" }
        catch ExactCalculation.Failure.unsupported { self.error = operation == .normalize ? "单位向量的根式超出精确支持范围" : "向量模长的根式超出精确支持范围" }
        catch { self.error = "计算超出支持范围" }
    }
}
