#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import MathEditorCore

struct UnitConversionView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var model: UnitConversionModel
    var body: some View {
        NavigationStack {
            Form {
                Section("换算") {
                    Picker("类别", selection: Binding(get: { model.category }, set: { model.setCategory($0) })) {
                        ForEach(ExactUnitConversion.Category.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.segmented)
                    Picker("从", selection: Binding(get: { model.from }, set: { model.setFrom($0) })) {
                        ForEach(model.units, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Picker("到", selection: Binding(get: { model.to }, set: { model.setTo($0) })) {
                        ForEach(model.units, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Button("交换单位") { model.swapUnits() }
                    TextField("整数、小数或分数", text: Binding(get: { model.input }, set: { model.setInput($0) }))
                        .textFieldStyle(.roundedBorder).accessibilityIdentifier("unit-input")
                    Button("换算") { model.calculate() }.accessibilityIdentifier("unit-calculate")
                    if let error = model.error { Text(error).foregroundStyle(.red).accessibilityIdentifier("unit-error") }
                }
                if let result = model.result {
                    Section("精确结果") { Text("\(result) \(model.to.rawValue)").textSelection(.enabled).accessibilityIdentifier("unit-result") }
                }
            }.navigationTitle("单位换算").toolbar { Button("完成") { dismiss() } }
        }
    }
}
#endif
