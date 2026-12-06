#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI

struct StatisticsView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var model: StatisticsModel
    @State private var calculation: Task<Void, Never>?
    @State private var generation = 0
    @State private var isCalculating = false

    private func cancelCalculation() {
        generation &+= 1
        calculation?.cancel()
        calculation = nil
        isCalculating = false
    }

    private func calculate() {
        cancelCalculation()
        model.setInput(model.input)
        let request = generation
        let snapshot = model
        isCalculating = true
        calculation = Task {
            let worker = Task.detached {
                var computed = snapshot
                computed.calculate()
                return computed
            }
            let computed = await withTaskCancellationHandler {
                await worker.value
            } onCancel: {
                worker.cancel()
            }
            guard !Task.isCancelled, generation == request else { return }
            model = computed
            isCalculating = false
            calculation = nil
        }
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("数据") {
                    Text("输入 1 至 100 个整数、小数或分数，用逗号或换行分隔。")
                        .font(.caption).foregroundStyle(.secondary)
                    TextEditor(text: Binding(get: { model.input }, set: { cancelCalculation(); model.setInput($0) }))
                        .frame(minHeight: 120).accessibilityLabel("统计数据")
                        .accessibilityIdentifier("statistics-input")
                    Button("计算") { calculate() }.accessibilityIdentifier("statistics-calculate")
                    if isCalculating {
                        ProgressView("正在计算")
                        Button("取消计算") { cancelCalculation() }.accessibilityIdentifier("statistics-cancel")
                    }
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
            .onDisappear { cancelCalculation() }
        }
    }
}
#endif
