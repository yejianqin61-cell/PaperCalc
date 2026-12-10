import Foundation

public enum ToolResultContent: Equatable, Sendable {
    case formulas([String], note: String?)
    case text(String)
}

public enum ToolResultFormatter {
    public static func content(for result: String) -> ToolResultContent {
        let sections = result.components(separatedBy: "；")
        let value = sections[0]
        let note = sections.count > 1 ? sections.dropFirst().joined(separator: "；") : nil
        let parts = value.components(separatedBy: "，")
        let lines = parts.compactMap { vectorLatex($0) ?? ResultTypesetter.latex(for: $0) }
        guard lines.count == parts.count else { return .text(result) }
        return .formulas(lines, note: note)
    }

    public static func content(forMatrix rows: [[String]]) -> ToolResultContent {
        let plain = rows.map { $0.joined(separator: "    ") }.joined(separator: "\n")
        let cells = rows.map { row in row.compactMap(ResultTypesetter.latex(for:)) }
        guard let width = rows.first?.count, width > 0,
              rows.allSatisfy({ $0.count == width }),
              cells.allSatisfy({ $0.count == width }) else { return .text(plain) }
        if rows.count == 1, width == 1 {
            return .formulas([cells[0][0]], note: nil)
        }
        let body = cells.map { $0.joined(separator: "&") }.joined(separator: "\\\\")
        return .formulas(["\\begin{bmatrix}\(body)\\end{bmatrix}"], note: nil)
    }

    public static func spokenMatrix(_ rows: [[String]]) -> String {
        if rows.count == 1, rows[0].count == 1 { return rows[0][0] }
        return rows.enumerated()
            .map { "第 \($0.offset + 1) 行：\($0.element.joined(separator: "，"))" }
            .joined(separator: "；")
    }

    private static func vectorLatex(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix("("), trimmed.hasSuffix(")") else { return nil }
        var depth = 0
        var separatesComponents = false
        for (offset, character) in trimmed.enumerated() {
            switch character {
            case "(":
                depth += 1
            case ")":
                depth -= 1
                if depth == 0, offset != trimmed.count - 1 { return nil }
            case "," where depth == 1:
                separatesComponents = true
            default:
                break
            }
        }
        guard depth == 0, separatesComponents,
              let inner = ResultTypesetter.latex(for: String(trimmed.dropFirst().dropLast())) else { return nil }
        return "\\left(\(inner)\\right)"
    }
}
