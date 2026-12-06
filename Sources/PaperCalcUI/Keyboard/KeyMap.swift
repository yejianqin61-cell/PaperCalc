import Foundation

/// Single mapping table translating keyboard surface labels to canonical `MathEditor` / `SPEC.md` §3 keys.
public enum KeyMap {
    public static let table: [String: String] = [
        "↶": "undo",
        "↷": "redo",
        "▭/▭": "fraction",
        "xⁿ": "pow",
        "eˣ": "exp_e",
        "10ˣ": "exp_10",
        "×10ⁿ": "times10pow",
        "nPr": "nPr",
        "nCr": "nCr",
        "mod": "mod",
        "x²": "sq",
        "x⁻¹": "reciprocal",
        "√": "sqrt",
        "ⁿ√": "nthroot",
        "|x|": "abs",
        "π": "pi",
        "e": "e",
        "%": "%",
        "n!": "!",
        "(−)": "neg",
        "−": "-",
        "×": "*",
        "÷": "/",
        "←": "left",
        "→": "right",
        "⌫": "backspace",
        "AC": "ac",
        "ANS": "ans",
        "=": "=",
        "方程＝": "=",
        "(": "(",
        ")": ")",
        "+": "+",
        ".": ".",
        "sin": "sin",
        "cos": "cos",
        "tan": "tan",
        "sin⁻¹": "asin",
        "cos⁻¹": "acos",
        "tan⁻¹": "atan",
        "sinh⁻¹": "asinh",
        "cosh⁻¹": "acosh",
        "tanh⁻¹": "atanh",
        "log": "log",
        "ln": "ln",
        "logₐ": "log_a",
        "∫": "integral",
        "∫ₐᵇ": "integral",
        "Σ": "sum",
        "d/dx": "derivative"
    ]

    /// Keys supported by `MathEditorCore.MathEditor.input(_:)` on Phase 1.
    public static let phase1CoreFunctions: Set<String> = ["sin", "cos", "tan", "log", "ln"]
    public static let phase1CoreOperators: Set<String> = ["+", "-", "*", "/", "(", ")"]
    public static let phase1CoreNavigation: Set<String> = ["left", "right"]

    /// Additional structured and relation keys enabled by Phase 3 (`SPEC.md` §3 / M1 P3-01).
    public static let phase3StructuredKeys: Set<String> = [
        "fraction", "pow", "exp_e", "exp_10", "times10pow", "nPr", "nCr", "mod", "sq", "reciprocal", "sqrt", "nthroot", "log_a", "ln", "integral", "sum", "derivative", "abs"
    ]
    public static let phase3Operators: Set<String> = ["+", "-", "*", "/", "%", "!", "=", "(", ")"]

    public static func editorKey(for uiLabel: String) -> String {
        if let mapped = table[uiLabel] {
            return mapped
        }
        return uiLabel
    }

    public static func isSupportedByPhase1Core(_ mappedKey: String) -> Bool {
        if mappedKey == "fraction" { return true }
        if phase1CoreFunctions.contains(mappedKey) { return true }
        if phase1CoreOperators.contains(mappedKey) { return true }
        if phase1CoreNavigation.contains(mappedKey) { return true }
        if mappedKey == "." || (!mappedKey.isEmpty && mappedKey.allSatisfy(\.isNumber)) {
            return true
        }
        if mappedKey.count == 1, let ch = mappedKey.first, ch.isLetter {
            return true
        }
        return false
    }

    public static func isSupportedByEditorCore(_ mappedKey: String) -> Bool {
        if ["ac", "neg", "pi", "undo", "redo"].contains(mappedKey) { return true }
        if mappedKey == "backspace" { return true }
        if phase3StructuredKeys.contains(mappedKey) { return true }
        if phase1CoreFunctions.contains(mappedKey) || ["asin", "acos", "atan", "sinh", "cosh", "tanh", "asinh", "acosh", "atanh"].contains(mappedKey) { return true }
        if phase3Operators.contains(mappedKey) { return true }
        if phase1CoreNavigation.contains(mappedKey) { return true }
        if mappedKey == "." || (!mappedKey.isEmpty && mappedKey.allSatisfy(\.isNumber)) {
            return true
        }
        if mappedKey.count == 1, let ch = mappedKey.first, ch.isLetter {
            return true
        }
        return false
    }
}
