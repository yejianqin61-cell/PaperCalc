import Foundation
import MathEditorCore

public struct StatisticsModel: Sendable {
    public enum Mode: String, CaseIterable, Sendable { case single = "单变量", paired = "配对数据" }
    public private(set) var mode: Mode = .single
    public private(set) var input = ""
    public private(set) var pairedInput = ""
    public private(set) var result: ExactStatistics.Result?
    public private(set) var pairedResult: ExactStatistics.PairedResult?
    public private(set) var error: String?
    public init() {}
    private mutating func clearResult() { result = nil; pairedResult = nil; error = nil }
    public mutating func setMode(_ value: Mode) { mode = value; clearResult() }
    public mutating func setInput(_ value: String) { input = value; clearResult() }
    public mutating func setPairedInput(_ value: String) { pairedInput = value; clearResult() }
    public mutating func calculate() {
        clearResult()
        func parse(_ text: String) -> [String] {
            text.trimmingCharacters(in: .whitespacesAndNewlines)
                .components(separatedBy: CharacterSet(charactersIn: ",，\n"))
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        }
        let items = parse(input), other = mode == .paired ? parse(pairedInput) : []
        guard !items.contains(where: { $0.isEmpty }), !other.contains(where: { $0.isEmpty }) else { error = "请填写每个数据，使用逗号或换行分隔"; return }
        do {
            if mode == .single { result = try ExactStatistics.summarize(items) }
            else { pairedResult = try ExactStatistics.summarizePairs(x: items, y: other) }
        }
        catch ExactStatistics.Failure.invalidCount { error = "请输入 1 至 100 个数据" }
        catch ExactStatistics.Failure.mismatchedCount { error = "两列数据数量必须相同" }
        catch LinearSystemSolver.Failure.invalidInput { error = "请输入整数、小数或分数，分母不能为零" }
        catch { self.error = "计算超出支持范围" }
    }
}
