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
                    Picker("统计类型", selection: Binding(get: { model.mode }, set: { cancelCalculation(); model.setMode($0) })) {
                        ForEach(StatisticsModel.Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.segmented)
                    Text("输入 1 至 100 个整数、小数或分数，用逗号或换行分隔。")
                        .font(.caption).foregroundStyle(.secondary)
                    if model.mode == .paired { Text("X 数据") }
                    TextEditor(text: Binding(get: { model.input }, set: { cancelCalculation(); model.setInput($0) }))
                        .frame(minHeight: 120).accessibilityLabel("统计数据")
                        .accessibilityIdentifier("statistics-input")
                    if model.mode == .paired {
                        Text("Y 数据（与 X 按顺序配对）")
                        TextEditor(text: Binding(get: { model.pairedInput }, set: { cancelCalculation(); model.setPairedInput($0) }))
                            .frame(minHeight: 120).accessibilityLabel("Y 统计数据")
                            .accessibilityIdentifier("statistics-paired-input")
                    }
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
                        Text("极差：\(result.range ?? "超出精确支持范围")")
                        Text("总体方差：\(result.populationVariance)")
                        Text("样本方差：\(result.sampleVariance ?? (result.count < 2 ? "至少需要两个数据" : "超出精确支持范围"))")
                        Text("总体标准差：\(result.populationStandardDeviation ?? "根式超出精确支持范围")")
                        Text("样本标准差：\(result.sampleStandardDeviation ?? (result.count < 2 ? "至少需要两个数据" : result.sampleVariance == nil ? "方差超出精确支持范围" : "根式超出精确支持范围"))")
                    }.accessibilityIdentifier("statistics-result")
                }
                if let result = model.pairedResult {
                    Section("精确配对统计") {
                        Text("数量：\(result.count)")
                        Text("X 均值：\(result.meanX)")
                        Text("Y 均值：\(result.meanY)")
                        Text("总体协方差：\(result.populationCovariance)")
                        Text("样本协方差：\(result.sampleCovariance ?? (result.count < 2 ? "至少需要两个数据" : "超出精确支持范围"))")
                        if let slope = result.slope, let intercept = result.intercept {
                            Text("回归：y = (\(slope))x + (\(intercept))")
                        } else { Text(result.regressionOutOfRange ? "回归超出精确支持范围" : "回归不可确定：X 数据没有变化") }
                        Text("决定系数 R²：\(result.determination ?? (result.determinationOutOfRange ? "超出支持范围" : "数据没有变化，无法计算"))")
                        Text("Pearson 相关系数 r：\(result.correlation ?? (result.correlationOutOfRange ? "超出精确支持范围" : "数据没有变化，无法计算"))")
                    }.accessibilityIdentifier("statistics-paired-result")
                }
            }
            .navigationTitle("统计")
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
