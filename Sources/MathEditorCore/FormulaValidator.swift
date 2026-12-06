/// A definite calculation error and the cursor location that can be edited to fix it.
public struct FormulaDiagnostic: Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case missingOperand, zeroDenominator }
    public enum Severity: Equatable, Sendable { case l1 }
    public let kind: Kind
    public let cursor: Cursor
    public var severity: Severity { .l1 }
    public var message: String { kind == .missingOperand ? "请补齐算式" : "分母不能为零" }
}

public enum FormulaValidator {
    public static func validate(_ snapshot: EditorSnapshot) -> [FormulaDiagnostic] {
        var diagnostics: [FormulaDiagnostic] = []
        func add(_ kind: FormulaDiagnostic.Kind, path: [CursorPath], position: Int) {
            guard diagnostics.count < 32 else { return }
            diagnostics.append(FormulaDiagnostic(kind: kind, cursor: Cursor(path: path, position: position)))
        }
        func zero(_ nodes: [FormulaNode]) -> Bool {
            let value: FormulaNode
            if nodes.count == 1 { value = nodes[0] }
            else if nodes.count == 2, nodes[0] == .operatorSymbol("-") || nodes[0] == .operatorSymbol("+") { value = nodes[1] }
            else { return false }
            guard case let .number(text) = value, !text.isEmpty,
                  text.utf8.contains(where: { $0 == 48 }),
                  text.utf8.allSatisfy({ $0 == 48 || $0 == 46 }),
                  text.filter({ $0 == "." }).count <= 1 else { return false }
            return true
        }
        func walk(_ nodes: [FormulaNode], path: [CursorPath], required: Bool, depth: Int) {
            guard depth < 64, diagnostics.count < 32 else { return }
            if nodes.isEmpty {
                if required { add(.missingOperand, path: path, position: 0) }
                return
            }
            if case let .operatorSymbol(op) = nodes[nodes.count - 1], ["+", "-", "*", "/", "mod", "nPr", "nCr"].contains(op) {
                add(.missingOperand, path: path, position: nodes.count)
            }
            for (index, node) in nodes.enumerated() {
                guard diagnostics.count < 32 else { return }
                func child(_ content: [FormulaNode], _ slot: Cell, required: Bool = true) {
                    walk(content, path: path + [CursorPath(atom: index, slot: slot)], required: required, depth: depth + 1)
                }
                switch node {
                case let .fraction(numerator, denominator):
                    child(numerator, .numerator)
                    let denPath = path + [CursorPath(atom: index, slot: .denominator)]
                    if zero(denominator) { add(.zeroDenominator, path: denPath, position: 0) }
                    else { child(denominator, .denominator) }
                case let .power(base, exponent): child(base, .base); child(exponent, .exponent)
                case let .radical(index, radicand):
                    if let index { child(index, .index) }
                    child(radicand, .radicand)
                case let .log(base, argument):
                    if let base { child(base, .base) }
                    child(argument, .argument)
                case let .function(_, argument, _): child(argument, .argument)
                case let .paren(content, _), let .abs(content, _): child(content, .content)
                case .operatorSymbol("/"):
                    var operand = index + 1
                    if operand < nodes.count && (nodes[operand] == .operatorSymbol("-") || nodes[operand] == .operatorSymbol("+")) { operand += 1 }
                    if operand < nodes.count {
                        let following = operand + 1
                        let ambiguous = following < nodes.count && [FormulaNode.operatorSymbol("!"), .operatorSymbol("%"), .operatorSymbol("nPr"), .operatorSymbol("nCr")].contains(nodes[following])
                        if !ambiguous && zero([nodes[operand]]) { add(.zeroDenominator, path: path, position: operand) }
                    }
                case .number, .variable, .operatorSymbol, .integral, .sum, .derivative: break
                }
            }
        }
        walk(snapshot.expression, path: [], required: false, depth: 0)
        return diagnostics
    }
}
