#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import MathEditorCore

struct ToolHeader: View {
    let symbolName: String
    let summary: String
    let badge: String?
    let detail: String?

    init(_ tool: CalculatorTool, badge: String? = nil, detail: String? = nil) {
        self.init(symbolName: tool.symbolName, summary: tool.summary, badge: badge, detail: detail)
    }

    init(symbolName: String, summary: String, badge: String? = nil, detail: String? = nil) {
        self.symbolName = symbolName
        self.summary = summary
        self.badge = badge
        self.detail = detail
    }

    var body: some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: symbolName)
                    .font(.title3)
                    .foregroundStyle(SemanticColors.accent)
                    .frame(width: 36, height: 36)
                    .background(RoundedRectangle(cornerRadius: 9).fill(SemanticColors.accent.opacity(0.12)))
                    .accessibilityHidden(true)
                Text(summary)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
                if let badge {
                    Spacer(minLength: 8)
                    Text(badge)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(SemanticColors.inkSecondary)
                        .accessibilityLabel("当前角度模式 \(badge)")
                }
            }
            if let detail {
                DisclosureGroup("支持范围") {
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(SemanticColors.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

struct ToolFormulaPreview: View {
    private static let height: CGFloat = 90

    let snapshot: EditorSnapshot
    let label: String

    var body: some View {
        MathEditorView(snapshot: snapshot, fontSize: 26, minimumHeight: Self.height)
            .frame(height: Self.height)
            .allowsHitTesting(false)
            .accessibilityLabel(label)
    }
}

struct ToolPrimaryButton: View {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
    }
}

struct ToolResultRow: View {
    private static let scrollingLength = 24

    let row: LabeledResult
    let spoken: String

    init(_ row: LabeledResult, spoken: String? = nil) {
        self.row = row
        self.spoken = spoken ?? row.spoken
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(row.label)
                .font(.subheadline)
                .foregroundStyle(SemanticColors.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            value
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(.isStaticText)
        .contentShape(Rectangle())
        .contextMenu {
            Button("复制") { Clipboard.copy(row.value) }
        }
    }

    @ViewBuilder
    private var value: some View {
        if case let .formulas(lines, nil) = ToolResultFormatter.content(for: row.value) {
            let formulas = HStack(spacing: 8) {
                ForEach(lines.indices, id: \.self) { index in
                    MathFormula(latex: lines[index], fontSize: 19)
                }
            }
            .fixedSize(horizontal: true, vertical: true)
            if row.value.count > Self.scrollingLength {
                ScrollView(.horizontal) { formulas }
            } else {
                formulas
            }
        } else {
            Text(row.value)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct ToolResultView: View {
    let content: ToolResultContent
    let spoken: String
    let label: String?
    let suffix: String?
    let copyText: String

    init(_ result: String, spoken: String? = nil, label: String? = nil, suffix: String? = nil) {
        self.init(content: ToolResultFormatter.content(for: result), spoken: spoken ?? result, label: label, suffix: suffix)
    }

    init(content: ToolResultContent, spoken: String, label: String? = nil, suffix: String? = nil, copyText: String? = nil) {
        self.content = content
        self.spoken = spoken
        self.label = label
        self.suffix = suffix
        self.copyText = copyText ?? spoken
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let label {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(SemanticColors.inkSecondary)
            }
            value
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(.isStaticText)
        .contentShape(Rectangle())
        .contextMenu {
            Button("复制") { Clipboard.copy(copyText) }
        }
    }

    @ViewBuilder
    private var value: some View {
        switch content {
        case let .formulas(lines, note):
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(lines.indices, id: \.self) { index in
                            MathFormula(latex: lines[index])
                        }
                    }
                    if let suffix {
                        Text(suffix)
                    }
                }
                .fixedSize(horizontal: true, vertical: true)
            }
            if let note {
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(SemanticColors.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case let .text(text):
            Text(suffix.map { "\(text) \($0)" } ?? text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
#endif
