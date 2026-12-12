#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import Foundation

extension AppearancePreference {
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct SettingsView: View {
    let angleUnit: AngleUnit
    let displayPrecision: Int
    let appearance: AppearancePreference
    let onSelectAngleUnit: (AngleUnit) -> Void
    let onSelectPrecision: (Int) -> Void
    let onSelectAppearance: (AppearancePreference) -> Void
    let onDone: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("计算") {
                    LabeledContent("角度单位") {
                        Picker("角度单位", selection: Binding(get: { angleUnit }, set: { onSelectAngleUnit($0) })) {
                            Text("角度").tag(AngleUnit.deg)
                            Text("弧度").tag(AngleUnit.rad)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .fixedSize()
                        .accessibilityIdentifier("settings-angle-unit")
                    }
                    precisionMenu
                }
                Section("外观") {
                    Picker("外观", selection: Binding(get: { appearance }, set: { onSelectAppearance($0) })) {
                        ForEach(AppearancePreference.allCases, id: \.self) { choice in
                            Text(choice.title).tag(choice)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("settings-appearance")
                }
                Section("关于") {
                    LabeledContent("版本", value: version)
                    LabeledContent("公式排版", value: "SwiftMath · Latin Modern")
                }
            }
            .navigationTitle("设置")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成", action: onDone)
                }
            }
        }
    }

    private var precisionMenu: some View {
        Menu {
            precisionOptions(10...20)
            Menu("21–30 位") {
                precisionOptions(21...30)
            }
        } label: {
            HStack {
                Text("显示精度")
                    .foregroundStyle(SemanticColors.ink)
                Spacer()
                Text("\(displayPrecision) 位")
                    .foregroundStyle(SemanticColors.inkSecondary)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(SemanticColors.inkSecondary)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("显示精度")
        .accessibilityValue("\(displayPrecision) 位有效数字")
        .accessibilityIdentifier("calculation-precision")
    }

    private func precisionOptions(_ range: ClosedRange<Int>) -> some View {
        ForEach(range, id: \.self) { precision in
            Button("\(precision) 位") {
                onSelectPrecision(precision)
            }
        }
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "开发版"
    }
}
#endif
