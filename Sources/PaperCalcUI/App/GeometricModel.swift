import Foundation
import MathEditorCore

public struct GeometricModel: Sendable {
    public enum Mode: String, CaseIterable, Sendable { case point = "恰好", cumulative = "至多", atLeast = "至少" }
    public private(set) var mode: Mode = .point
    public private(set) var trials = ""
    public private(set) var probability = ""
    public private(set) var result: String?
    public private(set) var expectedValue: String?
    public private(set) var variance: String?
    public private(set) var error: String?
    public private(set) var displayPrecision = 10
    public private(set) var isShowingDecimal = false
    private var exactValue: ExactCalculation.Value?
    public var canToggleFormat: Bool { exactValue.map { $0.exact != $0.decimal(significantDigits: displayPrecision) } ?? false }
    public init() {}
    private mutating func invalidate() { result = nil; expectedValue = nil; variance = nil; error = nil; exactValue = nil; isShowingDecimal = false }
    public mutating func clearResult() { invalidate() }
    private mutating func render() { guard let exactValue else { return }; result = isShowingDecimal ? "≈\(exactValue.decimal(significantDigits: displayPrecision))" : exactValue.exact }
    public mutating func toggleFormat() { guard canToggleFormat else { return }; isShowingDecimal.toggle(); render() }
    public mutating func setDisplayPrecision(_ value: Int) { guard ExactCalculation.Value.displayPrecisionRange.contains(value) else { return }; displayPrecision = value; if isShowingDecimal { render() } }
    public mutating func setTrials(_ value: String) { guard trials != value else { return }; trials = value; invalidate() }
    public mutating func setProbability(_ value: String) { guard probability != value else { return }; probability = value; invalidate() }
    public mutating func setMode(_ value: Mode) { guard mode != value else { return }; mode = value; invalidate() }
    public mutating func calculate() {
        invalidate()
        let text = trials.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.utf8.count <= 3, text.utf8.allSatisfy({ (48...57).contains($0) }), let n = Int(text), (1...30).contains(n) else { error = "试验次数请输入 1 至 30 的整数"; return }
        expectedValue = try? ExactGeometric.expectedValue(probability: probability)
        variance = try? ExactGeometric.variance(probability: probability)
        do {
            let exact: String
            switch mode {
            case .point: exact = try ExactGeometric.probability(trials: n, probability: probability)
            case .cumulative: exact = try ExactGeometric.cumulativeProbability(trials: n, probability: probability)
            case .atLeast: exact = try ExactGeometric.atLeastProbability(trials: n, probability: probability)
            }
            let parts = exact.split(separator: "/")
            let node: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
            exactValue = try ExactCalculation.value(for: EditorSnapshot(expression: [node], cursor: Cursor()))
            render()
        } catch ExactGeometric.Failure.invalidProbability { error = "成功概率必须大于 0 且不超过 1" }
          catch LinearSystemSolver.Failure.invalidInput { error = "概率请输入整数、小数或分数，分母不能为零" }
          catch { self.error = "计算超出支持范围" }
    }
}
