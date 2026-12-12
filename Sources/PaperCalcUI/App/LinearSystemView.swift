#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import MathEditorCore

struct LinearSystemView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var model: LinearSystemModel
    let onPrecisionChange: (Int) -> Void
    private let variables = ["x", "y", "z"]

    var body: some View {
        NavigationStack {
            Form {
                ToolHeader(.linearSystem)
                Section("方程组") {
                    Picker("未知数数量", selection: Binding(get: { model.dimension }, set: { model.setDimension($0) })) {
                        Text("二元").tag(2)
                        Text("三元").tag(3)
                    }
                    .pickerStyle(.segmented)
                    Text("输入整数、小数或分数，例如 -2、0.5 或 1/3。每行表示一个方程。")
                        .font(.caption).foregroundStyle(.secondary)
                    ForEach(0..<model.dimension, id: \.self) { row in
                        VStack(alignment: .leading, spacing: 6) {
                            Text("方程 \(row + 1)").font(.headline)
                            ForEach(0...model.dimension, id: \.self) { column in
                                let label = column == model.dimension ? "等号右侧" : "\(variables[column]) 的系数"
                                TextField(label, text: Binding(get: { model.value(row: row, column: column) }, set: { model.setValue($0, row: row, column: column) }))
                                    .textFieldStyle(.roundedBorder)
                                    .accessibilityLabel("方程 \(row + 1)，\(label)")
                                    .accessibilityIdentifier("linear-system-\(row)-\(column)")
                                if model.invalidCell?.row == row && model.invalidCell?.column == column {
                                    Text(model.cellErrorMessage ?? "请检查此项")
                                        .font(.caption).foregroundStyle(SemanticColors.error)
                                        .accessibilityIdentifier("linear-system-invalid-cell")
                                }
                            }
                        }
                    }
                    ToolPrimaryButton("求解") { model.solve() }
                        .accessibilityIdentifier("linear-system-solve")
                    Button("清空当前方程组") { model.clearCurrent() }
                        .accessibilityIdentifier("linear-system-clear")
                }
                if let result = model.result {
                    Section("结果") {
                        ToolResultView(result)
                            .accessibilityIdentifier("linear-system-result")
                        if model.canToggleFormat {
                            Button {
                                model.toggleFormat()
                            } label: {
                                Text(model.isShowingDecimal ? "精确值" : "小数")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .accessibilityIdentifier("linear-system-format-toggle")
                            Picker("小数有效数字", selection: Binding(get: { model.displayPrecision }, set: {
                                model.setDisplayPrecision($0)
                                onPrecisionChange($0)
                            })) {
                                ForEach(ExactCalculation.Value.displayPrecisionRange, id: \.self) { precision in
                                    Text("\(precision) 位").tag(precision)
                                }
                            }
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle("一次方程组")
            .toolbar { Button("完成") { dismiss() } }
        }
    }
}
#endif
