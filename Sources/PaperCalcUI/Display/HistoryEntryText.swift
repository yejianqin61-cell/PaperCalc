import MathEditorCore

public enum HistoryEntryText {
    public static func formula(for entry: CalculationHistoryEntry) -> String {
        FormulaValidator.isWithinComplexityLimits(entry.snapshot)
            ? FormulaReadableText.text(for: entry.snapshot.expression)
            : entry.formulaText
    }

    public static func spoken(for entry: CalculationHistoryEntry) -> String {
        "\(formula(for: entry)) 等于 \(entry.result)"
    }
}
