#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI

struct StatisticsView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var model: StatisticsModel
    var body: some View {
        NavigationStack {
            Form {
                Section("数据") {
                    Text("输入 1 至 100 个整数、小数或分数，用逗号或换行分隔。")
                        .font(.caption).foregroundStyle(.secondary)
                    TextEditor(text: Binding(get: { model.input }, set: { model.setInput($0) }))
                        .frame(minHeight: 120).accessibilityLabel("统计数据")
                        .accessibilityIdentifier("statistics-input")
                    Button("计算") { model.calculate() }.accessibilityIdentifier("statistics-calculate")
                    if let error = model.error { Text(error).foregroundStyle(.red).accessibilityIdentifier("statistics-error") }
                }
                if let result = model.result {
                    Section("精确结果") {
                        Text("数量：\(result.count)")
                        Text("均值：\(result.mean)")
                        Text("总体方差：\(result.populationVariance)")
                        Text("样本方差：\(result.sampleVariance ?? "至少需要两个数据")")
                    }.accessibilityIdentifier("statistics-result")
                }
            }
            .navigationTitle("单变量统计")
            .toolbar { Button("完成") { dismiss() } }
        }
    }
}
#endif
