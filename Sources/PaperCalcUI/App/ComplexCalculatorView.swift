#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI

struct ComplexCalculatorView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var model: ComplexCalculatorModel
    @State private var coordinator = ValueCalculationCoordinator<ComplexCalculatorModel>()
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
                ToolHeader(.complex)
                Section("运算") {
                    Picker("操作", selection: Binding(get: { model.operation }, set: { cancelCalculation(); model.setOperation($0) })) {
                        ForEach(ComplexCalculatorModel.Operation.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Text(model.operation == .squareRoot ? "输入实数，计算主平方根；支持部分有理数根式。" : model.operation == .complexSquareRoot ? "输入复数 A，支持主平方根实部和虚部均为有理数的情况。" : "输入实部和虚部，支持整数、小数或分数。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if model.operation == .squareRoot {
                    Section("实数被开方数") { field(.realA, label: "被开方数") }
                } else if model.operation == .complexSquareRoot {
                    Section("复数 A") { field(.realA, label: "A 的实部"); field(.imaginaryA, label: "A 的虚部") }
                } else {
                    Section("复数 A") { field(.realA, label: "A 的实部"); field(.imaginaryA, label: "A 的虚部") }
                    Section("复数 B") { field(.realB, label: "B 的实部"); field(.imaginaryB, label: "B 的虚部") }
                }
                Section {
                    ToolPrimaryButton("计算") { calculate() }.accessibilityIdentifier("complex-calculate")
                    if isCalculating {
                        ProgressView("正在计算")
                        Button("取消计算") { cancelCalculation() }.accessibilityIdentifier("complex-cancel")
                    }
                    if timedOut { Text("计算超时，请简化数值").foregroundStyle(SemanticColors.error).accessibilityIdentifier("complex-timeout") }
                    if let error = model.error { Text(error).foregroundStyle(SemanticColors.error).accessibilityIdentifier("complex-error") }
                }
                if let result = model.result {
                    Section("精确结果") { ToolResultView(result).accessibilityIdentifier("complex-result") }
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle("复数")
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
    private func field(_ field: ComplexCalculatorModel.Field, label: String) -> some View {
        VStack(alignment: .leading) {
            TextField(label, text: Binding(get: { model.value(field) }, set: { cancelCalculation(); model.setValue($0, field: field) }))
                .textFieldStyle(.roundedBorder).accessibilityIdentifier("complex-\(field.rawValue)")
            if model.invalidField == field { Text("请检查此项").font(.caption).foregroundStyle(SemanticColors.error) }
        }
    }
}
#endif
