import Foundation
import MathEditorCore

public struct BinomialModel {
    public enum Mode: String, CaseIterable, Sendable { case point = "恰好", cumulative = "至多", atLeast = "至少" }
    public private(set) var mode: Mode = .point
    public private(set) var trials = ""
    public private(set) var successes = ""
    public private(set) var probability = ""
    public private(set) var result: String?
    public private(set) var error: String?
    public init() {}
    private mutating func invalidate() { result = nil; error = nil }
    public mutating func setTrials(_ value: String) { trials = value; invalidate() }
    public mutating func setSuccesses(_ value: String) { successes = value; invalidate() }
    public mutating func setProbability(_ value: String) { probability = value; invalidate() }
    public mutating func setMode(_ value: Mode) { mode = value; invalidate() }
    public mutating func calculate() {
        invalidate()
        func integer(_ text: String) -> Int? {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, trimmed.utf8.count <= 3, trimmed.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
            return Int(trimmed)
        }
        guard let n = integer(trials), (0...30).contains(n) else { error = "试验次数请输入 0 至 30 的整数"; return }
        guard let k = integer(successes), (0...n).contains(k) else { error = "成功次数必须是 0 至试验次数的整数"; return }
        do {
            switch mode {
            case .point: result = try ExactBinomial.probability(trials: n, successes: k, probability: probability)
            case .cumulative: result = try ExactBinomial.cumulativeProbability(trials: n, successes: k, probability: probability)
            case .atLeast: result = try ExactBinomial.atLeastProbability(trials: n, successes: k, probability: probability)
            }
        }
        catch ExactBinomial.Failure.invalidProbability { error = "成功概率必须在 0 至 1 之间" }
        catch LinearSystemSolver.Failure.invalidInput { error = "概率请输入整数、小数或分数，分母不能为零" }
        catch { self.error = "计算超出支持范围" }
    }
}
