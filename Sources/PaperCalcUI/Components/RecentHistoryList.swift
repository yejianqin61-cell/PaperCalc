#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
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
                    .accessibilityLabel(HistoryEntryText.spoken(for: entry))
                    .accessibilityHint("轻点插回公式")
                    .accessibilityIdentifier("recent-history-row")
                }
            }
            .card()
        }
    }
}

private struct RecentHistoryRow: View {
    let entry: CalculationHistoryEntry

    var body: some View {
        HStack(spacing: 12) {
            TruncateIfTooWide(plainText: HistoryEntryText.formula(for: entry)) {
                HistoryFormula(entry: entry)
            }
            .font(.subheadline)
            .foregroundStyle(SemanticColors.ink)
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            TruncateIfTooWide(plainText: entry.result) {
                ResultValue(text: entry.result, fontSize: 18, colorName: "inkSecondary")
            }
            .font(.callout)
            .foregroundStyle(SemanticColors.inkSecondary)
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .trailing)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}
#endif
