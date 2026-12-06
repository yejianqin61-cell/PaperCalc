#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI

struct MatrixCalculatorView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var model: MatrixCalculatorModel

    var body: some View {
        NavigationStack {
            Form {
                Section("设置") {
                    Picker("运算", selection: Binding(get: { model.operation }, set: { model.setOperation($0) })) {
                        ForEach(MatrixCalculatorModel.Operation.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Text("输入整数、小数或分数，例如 -2、0.5 或 1/3。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                matrixSection(.a, name: "A")
                if model.operation == .add || model.operation == .multiply { matrixSection(.b, name: "B") }
                Section {
                    Button("计算") { model.calculate() }.accessibilityIdentifier("matrix-calculate")
                    if let error = model.error { Text(error).foregroundStyle(.red).accessibilityIdentifier("matrix-error") }
                }
                if let result = model.result {
                    Section("精确结果") {
                        ForEach(result.indices, id: \.self) { row in
                            Text(result[row].joined(separator: "    ")).textSelection(.enabled)
                        }
                    }.accessibilityIdentifier("matrix-result")
                }
            }
            .navigationTitle("矩阵")
            .toolbar { Button("完成") { dismiss() } }
        }
    }

    private func matrixSection(_ matrix: MatrixCalculatorModel.Matrix, name: String) -> some View {
        Section("矩阵 \(name)") {
            Picker("\(name) 的行数", selection: Binding(get: { model.rowCount(matrix) }, set: { model.setShape(matrix, rows: $0, columns: model.columnCount(matrix)) })) {
                ForEach(1...6, id: \.self) { Text("\($0)").tag($0) }
            }
            Picker("\(name) 的列数", selection: Binding(get: { model.columnCount(matrix) }, set: { model.setShape(matrix, rows: model.rowCount(matrix), columns: $0) })) {
                ForEach(1...6, id: \.self) { Text("\($0)").tag($0) }
            }
            ForEach(0..<model.rowCount(matrix), id: \.self) { row in
                ForEach(0..<model.columnCount(matrix), id: \.self) { column in
                    let label = "\(name) 第 \(row + 1) 行，第 \(column + 1) 列"
                    TextField(label, text: Binding(get: { model.value(matrix, row: row, column: column) }, set: { model.setValue($0, matrix: matrix, row: row, column: column) }))
                        .textFieldStyle(.roundedBorder)
                        .accessibilityLabel(label)
                        .accessibilityIdentifier("matrix-\(name)-\(row)-\(column)")
                    if model.invalidCell == .init(matrix: matrix, row: row, column: column) {
                        Text("请检查此项").font(.caption).foregroundStyle(.red)
                    }
                }
            }
        }
    }
}
#endif
