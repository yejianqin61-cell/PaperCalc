#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import MathEditorCore

struct UnitConversionView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var model: UnitConversionModel
    let onPrecisionChange: (Int) -> Void
    var body: some View {
        NavigationStack {
            Form {
                ToolHeader(.unitConversion)
                Section("换算") {
                    Picker("类别", selection: Binding(get: { model.category }, set: { model.setCategory($0) })) {
                        ForEach(ExactUnitConversion.Category.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Picker("从", selection: Binding(get: { model.from }, set: { model.setFrom($0) })) {
                        ForEach(model.units, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Picker("到", selection: Binding(get: { model.to }, set: { model.setTo($0) })) {
                        ForEach(model.units, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Button("交换单位") { model.swapUnits() }
                    TextField("整数、小数或分数", text: Binding(get: { model.input }, set: { model.setInput($0) }))
                        .textFieldStyle(.roundedBorder).accessibilityIdentifier("unit-input")
                    ToolPrimaryButton("换算") { model.calculate() }.accessibilityIdentifier("unit-calculate")
                    if let error = model.error { Text(error).foregroundStyle(SemanticColors.error).accessibilityIdentifier("unit-error") }
                }
                if let result = model.result {
                    Section(model.isShowingDecimal ? "小数结果" : "精确结果") {
                        ToolResultView(result, spoken: "\(result) \(model.to.rawValue)", suffix: model.to.rawValue)
                            .accessibilityIdentifier("unit-result")
                        if model.canToggleFormat {
                            Button {
                                model.toggleFormat()
                            } label: {
                                Text(model.isShowingDecimal ? "精确值" : "小数")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .accessibilityIdentifier("unit-format-toggle")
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
            .navigationTitle("单位换算")
            .toolbar { Button("完成") { dismiss() } }
        }
    }
}
#endif
