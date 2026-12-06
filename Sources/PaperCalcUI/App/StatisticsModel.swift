import Foundation
import MathEditorCore

public struct StatisticsModel: Sendable {
    public private(set) var input = ""
    public private(set) var result: ExactStatistics.Result?
    public private(set) var error: String?
    public init() {}
    public mutating func setInput(_ value: String) { input = value; result = nil; error = nil }
    public mutating func calculate() {
        result = nil; error = nil
        let items = input.components(separatedBy: CharacterSet(charactersIn: ",，\n"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard !items.contains(where: { $0.isEmpty }) else { error = "请填写每个数据，使用逗号或换行分隔"; return }
        do { result = try ExactStatistics.summarize(items) }
        catch ExactStatistics.Failure.invalidCount { error = "请输入 1 至 100 个数据" }
        catch LinearSystemSolver.Failure.invalidInput { error = "请输入整数、小数或分数，分母不能为零" }
        catch { self.error = "计算超出支持范围" }
    }
}
