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

    public static func cursorContext(in snapshot: EditorSnapshot) -> String {
        var nodes = snapshot.expression
        for step in snapshot.cursor.path {
            guard nodes.indices.contains(step.atom),
                  let cell = cells(of: nodes[step.atom]).first(where: { $0.0 == step.slot }) else {
                return "光标位置不可用"
            }
            nodes = cell.1
        }
        let position = snapshot.cursor.position
        guard (0...nodes.count).contains(position) else { return "光标位置不可用" }
        if nodes.isEmpty { return "当前单元格为空" }
        let before = position > 0 ? describe(nodes[position - 1]) : "单元格开头"
        let after = position < nodes.count ? describe(nodes[position]) : "单元格末尾"
        return "光标前，\(before)，光标后，\(after)"
    }

    /// Walk each insertion point, visiting a structured atom's cells in reading order.
    public static func cursorStep(in snapshot: EditorSnapshot, delta: Int) -> Cursor? {
        guard delta == -1 || delta == 1 else { return nil }
        var positions: [Cursor] = []
        appendPositions(in: snapshot.expression, path: [], to: &positions)
        guard let index = positions.firstIndex(of: snapshot.cursor) else { return nil }
        let next = index + delta
        guard positions.indices.contains(next) else { return snapshot.cursor }
        return positions[next]
    }

    private static func appendPositions(in nodes: [FormulaNode], path: [CursorPath], to positions: inout [Cursor]) {
        positions.append(Cursor(path: path, position: 0))
        for (index, node) in nodes.enumerated() {
            for (slot, children) in cells(of: node) {
                appendPositions(in: children, path: path + [CursorPath(atom: index, slot: slot)], to: &positions)
            }
            positions.append(Cursor(path: path, position: index + 1))
        }
    }

    private static func cells(of node: FormulaNode) -> [(Cell, [FormulaNode])] {
        switch node {
        case .number, .variable, .operatorSymbol: []
        case let .fraction(numerator, denominator): [(.numerator, numerator), (.denominator, denominator)]
        case let .power(base, exponent): [(.base, base), (.exponent, exponent)]
        case let .radical(index, radicand): (index.map { [(.index, $0)] } ?? []) + [(.radicand, radicand)]
        case let .log(base, argument): (base.map { [(.base, $0)] } ?? []) + [(.argument, argument)]
        case let .integral(lower, upper, body, _), let .sum(lower, upper, body): [(.lower, lower), (.upper, upper), (.body, body)]
        case let .derivative(_, body): [(.body, body)]
        case let .function(_, argument, _): [(.argument, argument)]
        case let .paren(content, _), let .abs(content, _): [(.content, content)]
        }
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
