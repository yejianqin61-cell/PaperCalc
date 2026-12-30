#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI

struct MatrixCalculatorView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var model: MatrixCalculatorModel
    @State private var coordinator = ValueCalculationCoordinator<MatrixCalculatorModel>()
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
                ToolHeader(.matrix)
                Section("设置") {
                    Picker("运算", selection: Binding(get: { model.operation }, set: { cancelCalculation(); model.setOperation($0) })) {
                        ForEach(MatrixCalculatorModel.Operation.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Text("输入整数、小数或分数，例如 -2、0.5 或 1/3。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                matrixSection(.a, name: "A")
                if model.operation == .add || model.operation == .subtract || model.operation == .multiply { matrixSection(.b, name: "B") }
                if model.operation == .scale {
                    Section("系数") {
                        TextField("数乘系数 c", text: Binding(get: { model.scalar }, set: { cancelCalculation(); model.setScalar($0) }))
                            .textFieldStyle(.roundedBorder).accessibilityIdentifier("matrix-scalar")
                    }
                }
                if model.operation == .power {
                    Section("指数") {
                        TextField("整数指数 n（−10 至 10）", text: Binding(get: { model.exponent }, set: { cancelCalculation(); model.setExponent($0) }))
                            .textFieldStyle(.roundedBorder).accessibilityIdentifier("matrix-exponent")
                    }
                }
                Section {
                    ToolPrimaryButton("计算") { calculate() }.accessibilityIdentifier("matrix-calculate")
                    if isCalculating {
                        ProgressView("正在计算")
                        Button("取消计算") { cancelCalculation() }.accessibilityIdentifier("matrix-cancel")
                    }
                    if let error = model.error { Text(error).foregroundStyle(SemanticColors.error).accessibilityIdentifier("matrix-error") }
                    if timedOut { Text("计算超时，请简化数值或缩小矩阵").foregroundStyle(SemanticColors.error).accessibilityIdentifier("matrix-timeout") }
                }
                if let result = model.result {
                    Section("精确结果") {
                        ToolResultView(
                            content: ToolResultFormatter.content(forMatrix: result),
                            spoken: ToolResultFormatter.spokenMatrix(result),
                            copyText: result.map { $0.joined(separator: "\t") }.joined(separator: "\n")
                        )
                        .accessibilityIdentifier("matrix-result")
                    }
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle("矩阵")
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

    private func matrixSection(_ matrix: MatrixCalculatorModel.Matrix, name: String) -> some View {
        Section("矩阵 \(name)") {
            HStack(spacing: 12) {
                Picker("\(name) 的行数", selection: Binding(get: { model.rowCount(matrix) }, set: { cancelCalculation(); model.setShape(matrix, rows: $0, columns: model.columnCount(matrix)) })) {
                    ForEach(1...6, id: \.self) { Text("\($0) 行").tag($0) }
                }
                .labelsHidden()
                Text("×")
                    .font(.subheadline)
                    .foregroundStyle(SemanticColors.inkSecondary)
                Picker("\(name) 的列数", selection: Binding(get: { model.columnCount(matrix) }, set: { cancelCalculation(); model.setShape(matrix, rows: model.rowCount(matrix), columns: $0) })) {
                    ForEach(1...6, id: \.self) { Text("\($0) 列").tag($0) }
                }
                .labelsHidden()
                Spacer()
            }
            HStack(spacing: 6) {
                matrixBracket(leading: true)
                VStack(spacing: 8) {
                    ForEach(0..<model.rowCount(matrix), id: \.self) { row in
                        HStack(spacing: 8) {
                            ForEach(0..<model.columnCount(matrix), id: \.self) { column in
                                let label = "\(name) 第 \(row + 1) 行，第 \(column + 1) 列"
                                VStack(spacing: 2) {
                                    TextField("0", text: Binding(get: { model.value(matrix, row: row, column: column) }, set: { cancelCalculation(); model.setValue($0, matrix: matrix, row: row, column: column) }))
                                        .multilineTextAlignment(.center)
                                        .textFieldStyle(.roundedBorder)
                                        .accessibilityLabel(label)
                                        .accessibilityIdentifier("matrix-\(name)-\(row)-\(column)")
                                    if model.invalidCell == .init(matrix: matrix, row: row, column: column) {
                                        Text("请检查此项").font(.caption2).foregroundStyle(SemanticColors.error)
                                    }
                                }
                            }
                        }
                    }
                }
                matrixBracket(leading: false)
            }
            .padding(.vertical, 4)
        }
    }

    private func matrixBracket(leading: Bool) -> some View {
        VStack(alignment: leading ? .leading : .trailing, spacing: 0) {
            Rectangle().frame(width: 7, height: 2)
            Rectangle().frame(width: 2)
            Rectangle().frame(width: 7, height: 2)
        }
        .foregroundStyle(SemanticColors.inkSecondary.opacity(0.65))
    }
}
#endif
