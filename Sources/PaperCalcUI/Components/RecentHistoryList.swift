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
            HistoryFormula(entry: entry)
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                .clipped()
            ResultValue(text: entry.result, fontSize: 18, colorName: "inkSecondary")
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .trailing)
                .clipped()
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}
#endif
