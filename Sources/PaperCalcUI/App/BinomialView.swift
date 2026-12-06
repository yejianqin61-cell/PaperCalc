#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI

struct BinomialView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var model: BinomialModel
    var body: some View {
        NavigationStack {
            Form {
                Section("二项分布") {
                    Text("独立重复试验，计算恰好、至多或至少成功 k 次的概率。")
                        .font(.caption).foregroundStyle(.secondary)
                    Picker("概率类型", selection: Binding(get: { model.mode }, set: { model.setMode($0) })) {
                        ForEach(BinomialModel.Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.segmented)
                    TextField("试验次数 n（0 至 30）", text: Binding(get: { model.trials }, set: { model.setTrials($0) }))
                        .textFieldStyle(.roundedBorder).accessibilityIdentifier("binomial-trials")
                    TextField("成功次数 k", text: Binding(get: { model.successes }, set: { model.setSuccesses($0) }))
                        .textFieldStyle(.roundedBorder).accessibilityIdentifier("binomial-successes")
                    TextField("单次成功概率 p（0 至 1）", text: Binding(get: { model.probability }, set: { model.setProbability($0) }))
                        .textFieldStyle(.roundedBorder).accessibilityIdentifier("binomial-probability")
                    Button("计算") { model.calculate() }.accessibilityIdentifier("binomial-calculate")
                    if let error = model.error { Text(error).foregroundStyle(.red).accessibilityIdentifier("binomial-error") }
                }
                if let result = model.result {
                    Section("精确结果") { Text("P(X \(model.mode == .point ? "=" : model.mode == .cumulative ? "≤" : "≥") k) = \(result)").textSelection(.enabled).accessibilityIdentifier("binomial-result") }
                }
            }.navigationTitle("二项分布").toolbar { Button("完成") { dismiss() } }
        }
    }
}
#endif
