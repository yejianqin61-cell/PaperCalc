import MathEditorCore

public enum FormulaReadableText {
    public static func text(for nodes: [FormulaNode]) -> String {
        nodes.map(piece).joined()
    }

    private static func piece(_ node: FormulaNode) -> String {
        switch node {
        case let .number(value), let .variable(value), let .operatorSymbol(value):
            return value
        case let .fraction(top, bottom):
            return "\(operand(top))/\(operand(bottom))"
        case let .power(base, exponent):
            return "\(operand(base))^\(operand(exponent))"
        case let .radical(index, radicand):
            guard let index else { return "√\(operand(radicand))" }
            return "\(slot(index))√(\(slot(radicand)))"
        case let .function(name, argument, _):
            return "\(name)(\(slot(argument)))"
        case let .paren(content, _):
            return "(\(slot(content)))"
        case let .abs(content, _):
            return "|\(slot(content))|"
        case let .log(base, argument):
            let subscripted = base.map { "_\(operand($0))" } ?? ""
            return "log\(subscripted)(\(slot(argument)))"
        case let .integral(lower, upper, body, variable):
            return "∫[\(slot(lower)),\(slot(upper))](\(slot(body)))d\(variable)"
        case let .sum(lower, upper, body):
            return "Σ[\(slot(lower)),\(slot(upper))](\(slot(body)))"
        case let .derivative(variable, body):
            return "d/d\(variable)(\(slot(body)))"
        }
    }

    private static func slot(_ nodes: [FormulaNode]) -> String {
        nodes.isEmpty ? "□" : text(for: nodes)
    }

    private static func operand(_ nodes: [FormulaNode]) -> String {
        standsAlone(nodes) ? slot(nodes) : "(\(slot(nodes)))"
    }

    private static func standsAlone(_ nodes: [FormulaNode]) -> Bool {
        let isNumber = nodes.allSatisfy { node in
            if case .number = node { return true }
            return false
        }
        if isNumber { return true }
        guard nodes.count == 1 else { return false }
        switch nodes[0] {
        case .variable, .paren, .abs, .function: return true
        default: return false
        }
    }
}
