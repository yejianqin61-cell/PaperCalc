import Foundation
import MathEditorCore

/// Width policy for the optional history sidebar.
public enum CalculatorLayout {
    public static func historySidebarWidth(availableWidth: Double, requested: Bool) -> Double {
        guard requested, availableWidth.isFinite, availableWidth >= 800 else { return 0 }
        return min(320, availableWidth * 0.35)
    }

    public static func formulaRows(_ nodes: [FormulaNode]) -> Int {
        nodes.map(rows(of:)).max() ?? 1
    }

    public static func editorHeight(rows: Int, availableHeight: Double) -> Double {
        let singleRow = 96.0
        let wanted = singleRow + Double(min(max(rows, 1), 4) - 1) * 40
        let ceiling = availableHeight.isFinite ? availableHeight * 0.3 : singleRow
        return max(singleRow, min(wanted, ceiling))
    }

    private static func rows(of node: FormulaNode) -> Int {
        switch node {
        case .number, .variable, .operatorSymbol:
            return 1
        case let .fraction(top, bottom):
            return formulaRows(top) + formulaRows(bottom)
        case let .power(base, exponent):
            return max(formulaRows(base), formulaRows(exponent))
        case let .radical(index, radicand):
            return max(formulaRows(index ?? []), formulaRows(radicand))
        case let .log(base, argument):
            return max(formulaRows(base ?? []), formulaRows(argument))
        case let .function(_, argument, _):
            return formulaRows(argument)
        case let .paren(content, _):
            return formulaRows(content)
        case let .abs(content, _):
            return formulaRows(content)
        case let .integral(_, _, body, _):
            return max(3, formulaRows(body))
        case let .sum(_, _, body):
            return max(3, formulaRows(body))
        case let .derivative(_, body):
            return max(2, formulaRows(body))
        }
    }
}
