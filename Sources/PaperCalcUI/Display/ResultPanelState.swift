import MathEditorCore

public enum ResultPanelState: Equatable {
    case hidden
    case calculating
    case result(String)
    case preview(String)
    case hint(String)

    public static func make(result: String?, preview: String?, isCalculating: Bool, isBlocked: Bool,
                            formula: [FormulaNode]) -> ResultPanelState {
        if isCalculating && !isBlocked { return .calculating }
        if let result { return .result(result) }
        if isBlocked { return .hidden }
        if let preview { return .preview(preview) }
        if formula.isEmpty { return .hidden }
        return .hint(FormulaReadableText.text(for: formula))
    }
}
