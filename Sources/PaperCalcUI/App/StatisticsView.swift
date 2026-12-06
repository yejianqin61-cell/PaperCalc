#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI

struct StatisticsView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var model: StatisticsModel
    @State private var coordinator = StatisticsCalculationCoordinator()
    @State private var isCalculating = false
    @State private var timedOut = false

    private func cancelCalculation() {
        coordinator.cancel()
        isCalculating = false
        timedOut = false
    }

    private func calculate() {
        cancelCalculation()
        model.setInput(model.input)
        coordinator.start(model)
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
                    if timedOut { Text("计算超时，请减少数据或简化数值").foregroundStyle(.red).accessibilityIdentifier("statistics-timeout") }
                }
                if let result = model.result {
                    Section("精确结果") {
                        Text("数量：\(result.count)")
                        Text("均值：\(result.mean)")
                        Text("最小值：\(result.minimum)")
                        Text("中位数：\(result.median)")
                        Text("最大值：\(result.maximum)")
                        Text("总体方差：\(result.populationVariance)")
                        Text("样本方差：\(result.sampleVariance ?? "至少需要两个数据")")
                    }.accessibilityIdentifier("statistics-result")
                }
            }
            .navigationTitle("单变量统计")
            .toolbar { Button("完成") { dismiss() } }
            .onAppear {
                coordinator.onStateChange = { state in
                    switch state {
                    case .idle: isCalculating = false
                    case .working: isCalculating = true
                    case let .success(computed): model = computed; isCalculating = false
                    case .timedOut: isCalculating = false; timedOut = true
                    }
                }
            }
            .onDisappear { cancelCalculation(); coordinator.onStateChange = nil }
        }
    }
}
#endif
