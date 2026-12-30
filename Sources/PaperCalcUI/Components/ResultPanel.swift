#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI

struct ResultPanel: View {
    private static let scrollingLength = 32

    let state: ResultPanelState
    let canToggleFormat: Bool
    let isShowingDecimal: Bool
    let onSelectDecimal: (Bool) -> Void
    let onCancel: () -> Void

    var body: some View {
        switch state {
        case .hidden:
            EmptyView()
        case .calculating:
            calculating.card()
        case let .result(value):
            result(value).card()
        case let .preview(value):
            preview(value).card()
        case let .hint(readable):
            hint(readable).card()
        }
    }

    private var calculating: some View {
        HStack(spacing: 10) {
            ProgressView()
                .controlSize(.small)
                .accessibilityLabel("正在计算")
            Text("正在计算")
                .font(.subheadline)
                .foregroundStyle(SemanticColors.inkSecondary)
            Spacer()
            Button("取消", action: onCancel)
                .accessibilityIdentifier("calculation-cancel")
        }
    }

    private func result(_ value: String) -> some View {
        HStack(spacing: 10) {
            Capsule()
                .fill(SemanticColors.accent)
                .frame(width: 3.5)
                .padding(.vertical, 2)
            VStack(alignment: .trailing, spacing: 3) {
                HStack {
                    caption("结果")
                    Spacer()
                    if canToggleFormat {
                        formatPicker
                    }
                }
                if value.count > Self.scrollingLength {
                    ScrollView(.horizontal) {
                        resultElement(value)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .accessibilityIdentifier("calculation-result-scroll")
                } else {
                    ScrollIfTooWide { resultElement(value) }
                }
            }
        }
        .animation(.snappy(duration: 0.22), value: isShowingDecimal)
        .contentShape(Rectangle())
        .contextMenu {
            Button("复制") { Clipboard.copy(value) }
        }
    }

    private func resultElement(_ value: String) -> some View {
        ResultValue(text: value)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(value)
            .accessibilityAddTraits(.isStaticText)
            .accessibilityIdentifier("calculation-result")
    }

    private func preview(_ value: String) -> some View {
        HStack {
            caption("预览")
            Spacer()
            ScrollIfTooWide {
                ResultValue(text: value, fontSize: 22, colorName: "inkSecondary")
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(value)
                    .accessibilityAddTraits(.isStaticText)
                    .accessibilityIdentifier("calculation-preview")
            }
        }
    }

    private func hint(_ readable: String) -> some View {
        HStack {
            caption("按 = 计算")
                .accessibilityLabel(readable)
                .accessibilityIdentifier("formula-preview")
            Spacer()
        }
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(SemanticColors.inkSecondary)
    }

    private var formatPicker: some View {
        Picker("结果格式", selection: Binding(get: { isShowingDecimal }, set: { onSelectDecimal($0) })) {
            Text("精确值").tag(false)
            Text("小数").tag(true)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .accessibilityIdentifier("calculation-format-toggle")
    }
}
#endif
