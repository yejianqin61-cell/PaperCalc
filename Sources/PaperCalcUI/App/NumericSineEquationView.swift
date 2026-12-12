#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import MathEditorCore

struct NumericSineEquationView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var model: NumericSineEquationModel
    @Binding private var lowerDraft: String
    @Binding private var upperDraft: String

    init(equation: NumericTrigonometricEquation, lowerDraft: Binding<String>, upperDraft: Binding<String>) {
        _lowerDraft = lowerDraft
        _upperDraft = upperDraft
        _model = State(initialValue: NumericSineEquationModel(equation: equation, lower: lowerDraft.wrappedValue, upper: upperDraft.wrappedValue))
    }

    var body: some View {
        NavigationStack {
            Form {
                ToolHeader(symbolName: "scope", summary: "在指定区间里找一个根")
                Section("搜索区间") {
                    Text("\(model.equation.function.rawValue)(\(model.equation.argumentDescription)) = \(model.equation.targetDescription)（\(model.equation.degrees ? "角度" : "弧度")）")
                    TextField("下限", text: Binding(get: { model.lower }, set: { model.setLower($0); lowerDraft = $0 }))
                        .accessibilityIdentifier("numeric-equation-lower")
                    TextField("上限", text: Binding(get: { model.upper }, set: { model.setUpper($0); upperDraft = $0 }))
                        .accessibilityIdentifier("numeric-equation-upper")
                    Text("端点可输入整数、小数、分数或科学计数法（如 1e-3），计算时按浮点数近似处理。")
                        .font(.caption).foregroundStyle(.secondary)
                    ToolPrimaryButton("搜索一个根") { model.solve() }
                        .accessibilityIdentifier("numeric-equation-solve")
                    Text("在指定区间内有限采样并搜索一个根。未找到夹逼不代表无解，可能存在未发现的根。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let result = model.result {
                    Section("结果") { ToolResultView(result).accessibilityIdentifier("numeric-equation-result") }
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle("区间数值求解")
            .toolbar { Button("完成") { dismiss() } }
        }
    }
}
#endif
