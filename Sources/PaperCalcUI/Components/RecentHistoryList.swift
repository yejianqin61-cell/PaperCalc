#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import SwiftMath
import MathEditorCore

struct RecentHistoryList: View {
    let entries: [CalculationHistoryEntry]
    let onSelect: (CalculationHistoryEntry) -> Void

    var body: some View {
        if !entries.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("最近 · 点一下插回")
                    .font(.caption)
                    .foregroundStyle(SemanticColors.inkSecondary)
                ForEach(entries) { entry in
                    Button {
                        onSelect(entry)
                    } label: {
                        RecentHistoryRow(entry: entry)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(spokenText(for: entry))
                    .accessibilityHint("轻点插回公式")
                    .accessibilityIdentifier("recent-history-row")
                }
            }
            .card()
        }
    }

    private func spokenText(for entry: CalculationHistoryEntry) -> String {
        let formula = FormulaValidator.isWithinComplexityLimits(entry.snapshot)
            ? FormulaReadableText.text(for: entry.snapshot.expression)
            : entry.formulaText
        return "\(formula) 等于 \(entry.result)"
    }
}

private struct RecentHistoryRow: View {
    let entry: CalculationHistoryEntry

    var body: some View {
        HStack(spacing: 12) {
            formula
                .frame(maxWidth: .infinity, alignment: .leading)
                .clipped()
            ResultValue(text: entry.result, fontSize: 18, colorName: "inkSecondary")
                .frame(maxWidth: .infinity, alignment: .trailing)
                .clipped()
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var formula: some View {
        if FormulaValidator.isWithinComplexityLimits(entry.snapshot) {
            MathFormula(
                latex: MTMathListBuilder.mathListToString(SnapshotToMathList.convert(entry.snapshot).mathList),
                fontSize: 18
            )
        } else {
            Text(entry.formulaText)
                .font(.subheadline)
                .foregroundStyle(SemanticColors.ink)
                .lineLimit(1)
        }
    }
}
#endif
