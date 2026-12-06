#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI

struct VectorCalculatorView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var model: VectorCalculatorModel
    var body: some View {
        NavigationStack {
            Form {
                Section("设置") {
                    Picker("维数", selection: Binding(get: { model.dimension }, set: { model.setDimension($0) })) {
                        ForEach(1...6, id: \.self) { Text("\($0) 维").tag($0) }
                    }
                    Picker("运算", selection: Binding(get: { model.operation }, set: { model.setOperation($0) })) {
                        ForEach(VectorCalculatorModel.Operation.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Text("输入整数、小数或分数；叉积限三维。 ").font(.caption).foregroundStyle(.secondary)
                }
                vectorSection(.a, name: "A")
                if model.operation != .scale && model.operation != .magnitude { vectorSection(.b, name: "B") }
                if model.operation == .scale {
                    Section("系数") {
                        TextField("数乘系数 c", text: Binding(get: { model.scalar }, set: { model.setScalar($0) }))
                            .textFieldStyle(.roundedBorder).accessibilityIdentifier("vector-scalar")
                    }
                }
                Section {
                    Button("计算") { model.calculate() }.accessibilityIdentifier("vector-calculate")
                    if let error = model.error { Text(error).foregroundStyle(.red).accessibilityIdentifier("vector-error") }
                }
                if let result = model.result {
                    Section("精确结果") { Text(result).textSelection(.enabled).accessibilityIdentifier("vector-result") }
                }
            }
            .navigationTitle("向量")
            .toolbar { Button("完成") { dismiss() } }
        }
    }
    private func vectorSection(_ vector: VectorCalculatorModel.Vector, name: String) -> some View {
        Section("向量 \(name)") {
            ForEach(0..<model.dimension, id: \.self) { index in
                let label = "\(name) 第 \(index + 1) 个分量"
                TextField(label, text: Binding(get: { model.value(vector, index: index) }, set: { model.setValue($0, vector: vector, index: index) }))
                    .textFieldStyle(.roundedBorder).accessibilityLabel(label).accessibilityIdentifier("vector-\(name)-\(index)")
                if model.invalidCell == .init(vector: vector, index: index) {
                    Text("请检查此项").font(.caption).foregroundStyle(.red)
                }
            }
        }
    }
}
#endif
