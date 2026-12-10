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

    static func shows(_ entry: CalculationHistoryEntry, matching query: String) -> Bool {
        let term = searchKey(query)
        return !term.isEmpty && searchKey(formula(for: entry)).contains(term)
    }

    private static func searchKey(_ text: String) -> String {
        String(text.lowercased().compactMap { character -> Character? in
            switch character {
            case "×": return "*"
            case "÷": return "/"
            case "−": return "-"
            default: return character.isWhitespace ? nil : character
            }
        })
    }
}
