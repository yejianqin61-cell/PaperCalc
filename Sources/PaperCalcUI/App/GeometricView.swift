#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import MathEditorCore

struct GeometricView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var model: GeometricModel
    let onPrecisionChange: (Int) -> Void
    @State private var coordinator = ValueCalculationCoordinator<GeometricModel>()
    @State private var isCalculating = false
    @State private var timedOut = false

    private func cancelCalculation() { coordinator.cancel(); isCalculating = false; timedOut = false }
    private func calculate() {
        cancelCalculation()
        model.clearResult()
        coordinator.start(model) { snapshot in var result = snapshot; result.calculate(); return result }
    }
    var body: some View {
        NavigationStack {
            Form {
                ToolHeader(.geometric)
                Section("几何分布") {
                    Text("独立重复试验，X 表示首次成功所需的试验次数。")
                        .font(.caption).foregroundStyle(.secondary)
                    Picker("概率类型", selection: Binding(get: { model.mode }, set: { cancelCalculation(); model.setMode($0) })) {
                        ForEach(GeometricModel.Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.segmented)
                    TextField("试验次数 k（1 至 30）", text: Binding(get: { model.trials }, set: { cancelCalculation(); model.setTrials($0) }))
                        .textFieldStyle(.roundedBorder).accessibilityIdentifier("geometric-trials")
                    TextField("单次成功概率 p（大于 0，不超过 1）", text: Binding(get: { model.probability }, set: { cancelCalculation(); model.setProbability($0) }))
                        .textFieldStyle(.roundedBorder).accessibilityIdentifier("geometric-probability")
                    ToolPrimaryButton("计算") { calculate() }.accessibilityIdentifier("geometric-calculate")
                    if isCalculating {
                        ProgressView("正在计算")
                        Button("取消计算") { cancelCalculation() }.accessibilityIdentifier("geometric-cancel")
                    }
                    if timedOut { Text("计算超时，请简化参数").foregroundStyle(SemanticColors.error).accessibilityIdentifier("geometric-timeout") }
                    if let error = model.error { Text(error).foregroundStyle(SemanticColors.error).accessibilityIdentifier("geometric-error") }
                }
                if let result = model.result {
                    Section(model.isShowingDecimal ? "小数结果" : "精确结果") {
                        let event = "P(X \(model.mode == .point ? "=" : model.mode == .cumulative ? "≤" : "≥") k)"
                        ToolResultView(result, spoken: "\(event) \(model.isShowingDecimal ? "" : "= ")\(result)", label: event)
                            .accessibilityIdentifier("geometric-result")
                        if model.canToggleFormat {
                            Button {
                                model.toggleFormat()
                            } label: {
                                Text(model.isShowingDecimal ? "精确值" : "小数")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .accessibilityIdentifier("geometric-format-toggle")
                            Picker("小数有效数字", selection: Binding(get: { model.displayPrecision }, set: { model.setDisplayPrecision($0); onPrecisionChange($0) })) {
                                ForEach(ExactCalculation.Value.displayPrecisionRange, id: \.self) { Text("\($0) 位").tag($0) }
                            }
                        }
                    }
                }
                if model.result != nil || model.expectedValue != nil || model.variance != nil {
                    Section("分布特征") {
                        ToolResultRow(
                            LabeledResult(label: "期望 E(X)（精确）", value: model.expectedValue ?? "超出支持范围"),
                            spoken: "期望 E(X)（精确）= \(model.expectedValue ?? "超出支持范围")"
                        )
                        ToolResultRow(
                            LabeledResult(label: "方差 Var(X)（精确）", value: model.variance ?? "超出支持范围"),
                            spoken: "方差 Var(X)（精确）= \(model.variance ?? "超出支持范围")"
                        )
                    }
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle("几何分布")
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
