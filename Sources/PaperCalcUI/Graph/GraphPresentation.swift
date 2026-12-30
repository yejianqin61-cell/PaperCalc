import Foundation

public enum GraphFormulaFormatter {
    private static let superscripts: [Character: Character] = [
        "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴",
        "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹",
        "-": "⁻", "+": "⁺", "n": "ⁿ"
    ]

    public static func pretty(_ raw: String) -> String {
        let replacedPowers = replaceParenthesizedPowers(raw)
        var output = ""
        let characters = Array(replacedPowers)
        for (index, ch) in characters.enumerated() {
            let previous: Character? = index > 0 ? characters[index - 1] : nil
            let isUnary = previous == nil || previous == "(" || previous == " " || previous == "="
            if ch == "-" {
                output.append(isUnary ? "−" : " − ")
            } else if ch == "+" {
                output.append(isUnary ? "+" : " + ")
            } else if ch == "*" {
                output.append("·")
            } else {
                output.append(ch)
            }
        }
        return output
    }

    private static func replaceParenthesizedPowers(_ text: String) -> String {
        var result = ""
        var index = text.startIndex
        while index < text.endIndex {
            if text[index...].hasPrefix("^("),
               let close = text[text.index(index, offsetBy: 2)...].firstIndex(of: ")") {
                let inner = text[text.index(index, offsetBy: 2)..<close]
                if !inner.isEmpty && inner.allSatisfy({ superscripts[$0] != nil }) {
                    for ch in inner {
                        if let sup = superscripts[ch] {
                            result.append(sup)
                        }
                    }
                    index = text.index(after: close)
                    continue
                }
            }
            result.append(text[index])
            index = text.index(after: index)
        }
        return result
    }
}

public struct GraphAnnotationPlacement: Equatable, Sendable {
    public enum Vertical: Equatable, Sendable {
        case above
        case below
    }

    public enum Horizontal: Equatable, Sendable {
        case leading
        case center
        case trailing
    }

    public let vertical: Vertical
    public let horizontal: Horizontal

    public static func resolve(label: String, x: Double, viewport: GraphViewport) -> GraphAnnotationPlacement {
        let vertical: Vertical = label.contains("极小") ? .below : .above
        guard viewport.isValid, viewport.xSpan > 0 else {
            return GraphAnnotationPlacement(vertical: vertical, horizontal: .center)
        }
        let ratio = (x - viewport.xMin) / viewport.xSpan
        let horizontal: Horizontal
        if ratio < 0.22 {
            horizontal = .leading
        } else if ratio > 0.78 {
            horizontal = .trailing
        } else {
            horizontal = .center
        }
        return GraphAnnotationPlacement(vertical: vertical, horizontal: horizontal)
    }
}
