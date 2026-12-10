#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import SwiftMath
import MathEditorCore

struct HistoryFormula: View {
    let entry: CalculationHistoryEntry

    var body: some View {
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

struct HistoryEntryRow: View {
    let entry: CalculationHistoryEntry

    var body: some View {
        VStack(spacing: 4) {
            TruncateIfTooWide(plainText: HistoryEntryText.formula(for: entry)) {
                HistoryFormula(entry: entry)
            }
            .font(.subheadline)
            .foregroundStyle(SemanticColors.ink)
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            TruncateIfTooWide(plainText: entry.result) {
                ResultValue(text: entry.result, fontSize: 16, colorName: "inkSecondary")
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
