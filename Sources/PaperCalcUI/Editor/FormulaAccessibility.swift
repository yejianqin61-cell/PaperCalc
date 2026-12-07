import MathEditorCore

/// Spoken structure for the editor's accessibility value; this does not change the formula.
public enum FormulaAccessibility {
    public static func description(of nodes: [FormulaNode]) -> String {
        guard !nodes.isEmpty else { return "空公式" }
        return nodes.map(describe).joined(separator: "，")
    }

    public static func cursorDescription(_ cursor: Cursor) -> String {
        let path = cursor.path.map { step in
            "第\(step.atom + 1)项的\(cellName(step.slot))"
        }
        let location = path.isEmpty ? "主公式" : path.joined(separator: "，")
        return "光标位于\(location)，第\(cursor.position + 1)个插入位置"
    }

    private static func cellName(_ cell: Cell) -> String {
        switch cell {
        case .numerator: "分子"
        case .denominator: "分母"
        case .argument: "参数"
        case .content: "内容"
        case .base: "底数"
        case .exponent: "指数"
        case .index: "根指数"
        case .radicand: "被开方数"
        case .lower: "下限"
        case .upper: "上限"
        case .body: "表达式"
        }
    }

    private static func describe(_ node: FormulaNode) -> String {
        switch node {
        case let .number(value), let .variable(value):
            return value
        case let .operatorSymbol(value):
            return ["+": "加", "-": "减", "*": "乘", "/": "除以", "=": "等于", "%": "百分号"][value] ?? value
        case let .fraction(numerator, denominator):
            return "分数，分子，\(description(of: numerator))，分母，\(description(of: denominator))，分数结束"
        case let .power(base, exponent):
            return "幂，底数，\(description(of: base))，指数，\(description(of: exponent))，幂结束"
        case let .radical(index, radicand):
            let prefix = index.map { "根指数，\(description(of: $0))" } ?? "平方根"
            return "\(prefix)，被开方数，\(description(of: radicand))，根式结束"
        case let .log(base, argument):
            let prefix = base.map { "对数，底数，\(description(of: $0))" } ?? "自然对数"
            return "\(prefix)，真数，\(description(of: argument))，对数结束"
        case let .integral(lower, upper, body, variable):
            return "积分，下限，\(description(of: lower))，上限，\(description(of: upper))，被积式，\(description(of: body))，变量，\(variable)，积分结束"
        case let .sum(lower, upper, body):
            return "求和，下限，\(description(of: lower))，上限，\(description(of: upper))，求和式，\(description(of: body))，求和结束"
        case let .derivative(variable, body):
            return "对 \(variable) 求导，表达式，\(description(of: body))，求导结束"
        case let .function(name, argument, close):
            return "函数 \(name)，参数，\(description(of: argument))，\(closing(close, kind: "函数"))"
        case let .paren(content, close):
            return "左括号，\(description(of: content))，\(closing(close, kind: "括号"))"
        case let .abs(content, close):
            return "绝对值，\(description(of: content))，\(closing(close, kind: "绝对值"))"
        }
    }

    private static func closing(_ state: CloseState, kind: String) -> String {
        state == .ghost ? "\(kind)未闭合" : "\(kind)结束"
    }
}
