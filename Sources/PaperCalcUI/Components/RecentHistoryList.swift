#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import MathEditorCore

struct RecentHistoryList: View {
    let entries: [CalculationHistoryEntry]
    let onSelect: (CalculationHistoryEntry) -> Void

    var body: some View {
        if !entries.isEmpty {
            VStack(alignment: .leading, spacing: 5) {
                Text("最近 · 点一下插回")
                    .font(.caption2)
                    .foregroundStyle(SemanticColors.inkSecondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(entries) { entry in
                            Button {
                                onSelect(entry)
                            } label: {
                                RecentHistoryChip(entry: entry)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(HistoryEntryText.spoken(for: entry))
                            .accessibilityHint("轻点插回公式")
                            .accessibilityIdentifier("recent-history-row")
                        }
                    }
                }
            }
            .card()
        }
    }
}

private struct RecentHistoryChip: View {
    let entry: CalculationHistoryEntry

    var body: some View {
        HStack(spacing: 6) {
            TruncateIfTooWide(plainText: HistoryEntryText.formula(for: entry)) {
                HistoryFormula(entry: entry, fontSize: 15)
            }
            .font(.footnote)
            .foregroundStyle(SemanticColors.ink)
            Text("=")
                .font(.caption)
                .foregroundStyle(SemanticColors.inkSecondary)
            TruncateIfTooWide(plainText: entry.result) {
                ResultValue(text: entry.result, fontSize: 15, colorName: "accent")
            }
            .font(.footnote.weight(.medium))
            .foregroundStyle(SemanticColors.accent)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .frame(minHeight: 36)
        .background(RoundedRectangle(cornerRadius: 10).fill(SemanticColors.screenBg))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(SemanticColors.keyBorder.opacity(0.45), lineWidth: 0.7)
        )
        .contentShape(Rectangle())
    }
}
#endif
