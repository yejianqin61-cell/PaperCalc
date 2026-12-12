#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI

struct VectorCalculatorView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var model: VectorCalculatorModel
    @State private var coordinator = ValueCalculationCoordinator<VectorCalculatorModel>()
    @State private var isCalculating = false
    @State private var timedOut = false

    private func cancelCalculation() { coordinator.cancel(); isCalculating = false; timedOut = false }
    private func calculate() {
        cancelCalculation()
        model.clearResult()
        coordinator.start(model) { snapshot in
            var result = snapshot
            result.calculate()
            return result
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                ToolHeader(.vector)
                Section("设置") {
                    Picker("维数", selection: Binding(get: { model.dimension }, set: { cancelCalculation(); model.setDimension($0) })) {
                        ForEach(1...6, id: \.self) { Text("\($0) 维").tag($0) }
                    }
                    Picker("运算", selection: Binding(get: { model.operation }, set: { cancelCalculation(); model.setOperation($0) })) {
                        ForEach(VectorCalculatorModel.Operation.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Text("输入整数、小数或分数；叉积限三维。 ").font(.caption).foregroundStyle(.secondary)
                    if model.operation == .normalize {
                        Text("单位向量支持非零向量；根式结果受精确计算范围限制。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                vectorSection(.a, name: "A")
                if model.operation != .scale && model.operation != .magnitude && model.operation != .normalize { vectorSection(.b, name: "B") }
                if model.operation == .scale {
                    Section("系数") {
                        TextField("数乘系数 c", text: Binding(get: { model.scalar }, set: { cancelCalculation(); model.setScalar($0) }))
                            .textFieldStyle(.roundedBorder).accessibilityIdentifier("vector-scalar")
                    }
                }
                Section {
                    ToolPrimaryButton("计算") { calculate() }.accessibilityIdentifier("vector-calculate")
                    if isCalculating {
                        ProgressView("正在计算")
                        Button("取消计算") { cancelCalculation() }.accessibilityIdentifier("vector-cancel")
                    }
                    if timedOut { Text("计算超时，请简化数值").foregroundStyle(SemanticColors.error).accessibilityIdentifier("vector-timeout") }
                    if let error = model.error { Text(error).foregroundStyle(SemanticColors.error).accessibilityIdentifier("vector-error") }
                }
                if let result = model.result {
                    Section("精确结果") { ToolResultView(result).accessibilityIdentifier("vector-result") }
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle("向量")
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
    private func vectorSection(_ vector: VectorCalculatorModel.Vector, name: String) -> some View {
        Section("向量 \(name)") {
            ForEach(0..<model.dimension, id: \.self) { index in
                let label = "\(name) 第 \(index + 1) 个分量"
                TextField(label, text: Binding(get: { model.value(vector, index: index) }, set: { cancelCalculation(); model.setValue($0, vector: vector, index: index) }))
                    .textFieldStyle(.roundedBorder).accessibilityLabel(label).accessibilityIdentifier("vector-\(name)-\(index)")
                if model.invalidCell == .init(vector: vector, index: index) {
                    Text("请检查此项").font(.caption).foregroundStyle(SemanticColors.error)
                }
            }
        }
    }
}
#endif
