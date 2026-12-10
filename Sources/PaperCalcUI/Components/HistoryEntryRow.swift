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
            HistoryFormula(entry: entry)
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                .clipped()
            ResultValue(text: entry.result, fontSize: 16, colorName: "inkSecondary")
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .trailing)
                .clipped()
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}
#endif
