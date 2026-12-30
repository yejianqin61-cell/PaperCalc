#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI

struct ToolsView: View {
    @Environment(\.dismiss) private var dismiss
    let sections: [ToolSection]
    let isFormulaTooComplex: Bool
    let onSelect: (CalculatorTool) -> Void

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 10)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(sections) { section in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(section.group.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(SemanticColors.inkSecondary)
                                .accessibilityAddTraits(.isHeader)
                            LazyVGrid(columns: columns, spacing: 10) {
                                ForEach(section.tools) { tool in
                                    cell(tool)
                                }
                            }
                        }
                    }
                    if isFormulaTooComplex {
                        Text("当前公式过于复杂，依赖公式的功能暂时不能用。")
                            .font(.footnote)
                            .foregroundStyle(SemanticColors.inkSecondary)
                    }
                }
                .padding(16)
            }
            .accessibilityIdentifier("tools-scroll")
            .background(SemanticColors.screenBg)
            .navigationTitle("工具")
            .toolbar { Button("完成") { dismiss() } }
        }
    }

    private func badgeColor(for group: ToolGroup) -> Color {
        switch group {
        case .equations: return .indigo
        case .algebra: return .purple
        case .calculus: return .blue
        case .linearAlgebra: return .teal
        case .statistics: return .orange
        case .conversion: return .mint
        case .graphing: return .pink
        }
    }

    private func cell(_ tool: CalculatorTool) -> some View {
        let isEnabled = tool.isEnabled(formulaTooComplex: isFormulaTooComplex)
        let color = badgeColor(for: tool.group)
        return Button {
            onSelect(tool)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: tool.symbolName)
                    .font(.headline)
                    .foregroundStyle(color)
                    .frame(width: 36, height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(color.opacity(0.14))
                    )
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tool.title)
                        .font(.body.weight(.medium))
                        .foregroundStyle(SemanticColors.ink)
                    Text(tool.summary)
                        .font(.caption)
                        .foregroundStyle(SemanticColors.inkSecondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14).fill(SemanticColors.editorBg))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(SemanticColors.keyBorder.opacity(0.35), lineWidth: 0.7)
            )
            .shadow(color: Color.black.opacity(0.04), radius: 5, y: 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.4)
        .toolOpenIdentifier(tool)
    }
}

private extension View {
    @ViewBuilder
    func toolOpenIdentifier(_ tool: CalculatorTool) -> some View {
        switch tool {
        case .linearSystem: accessibilityIdentifier("linear-system-open")
        case .expansion: accessibilityIdentifier("expansion-open")
        case .factorization: accessibilityIdentifier("factorization-open")
        case .identity: accessibilityIdentifier("trigonometric-identity-open")
        case .rationalCancellation: accessibilityIdentifier("rational-cancellation-open")
        case .complex: accessibilityIdentifier("complex-open")
        case .limit: accessibilityIdentifier("polynomial-limit-open")
        case .series: accessibilityIdentifier("series-open")
        case .antiderivative: accessibilityIdentifier("antiderivative-open")
        case .matrix: accessibilityIdentifier("matrix-open")
        case .vector: accessibilityIdentifier("vector-open")
        case .statistics: accessibilityIdentifier("statistics-open")
        case .binomial: accessibilityIdentifier("binomial-open")
        case .geometric: accessibilityIdentifier("geometric-open")
        case .unitConversion: accessibilityIdentifier("unit-open")
        case .graph: accessibilityIdentifier("open-graph-demo-button")
        }
    }
}
#endif
