import Foundation

public enum Cell: String, Codable, Equatable, Sendable {
    case numerator, denominator, argument
}

public struct CursorPath: Codable, Equatable, Sendable {
    public var atom: Int
    public var slot: Cell
    public init(atom: Int, slot: Cell) {
        self.atom = atom
        self.slot = slot
    }
}

public struct Cursor: Codable, Equatable, Sendable {
    public var path: [CursorPath]
    public var position: Int
    public init(path: [CursorPath] = [], position: Int = 0) {
        self.path = path
        self.position = position
    }
}

public enum CloseState: String, Codable, Equatable, Sendable {
    case ghost, real
}

public indirect enum FormulaNode: Codable, Equatable, Sendable {
    case number(String)
    case variable(String)
    case operatorSymbol(String)
    case fraction([FormulaNode], [FormulaNode])
    case function(String, [FormulaNode], close: CloseState)
}

public struct EditorSnapshot: Codable, Equatable, Sendable {
    public var expression: [FormulaNode]
    public var cursor: Cursor
    public init(expression: [FormulaNode], cursor: Cursor) {
        self.expression = expression
        self.cursor = cursor
    }
}

/// IR boundary draft only; evaluation and operator semantics are intentionally deferred.
public indirect enum MathIR: Codable, Equatable, Sendable {
    case literal(String)
    case symbol(String)
    case sequence([MathIR])
    case fraction(MathIR, MathIR)
    case call(String, [MathIR])
    case hole
}

public extension FormulaNode {
    var ir: MathIR {
        return switch self {
        case let .number(text): .literal(text)
        case let .variable(name), let .operatorSymbol(name): .symbol(name)
        case let .fraction(numerator, denominator):
            .fraction(MathIR.cell(numerator), MathIR.cell(denominator))
        case let .function(name, argument, _): .call(name, [MathIR.cell(argument)])
        }
    }
}

private extension MathIR {
    static func cell(_ nodes: [FormulaNode]) -> MathIR {
        return switch nodes.count {
        case 0: .hole
        case 1: nodes[0].ir
        default: .sequence(nodes.map(\.ir))
        }
    }
}

public struct MathEditor {
    public private(set) var expression: [FormulaNode] = []
    public private(set) var cursor = Cursor()

    public init() {}

    public mutating func input(_ key: String) {
        guard !key.isEmpty else { return }
        if key == "fraction" { insertFraction(); return }
        if ["sin", "cos", "tan", "log", "ln"].contains(key) { insertFunction(key); return }
        if key == ")" { _ = replaceGhostClose(); return }
        let node: FormulaNode
        if key.allSatisfy(\.isNumber) || key == "." {
            if appendToPreviousNumber(key) { return }
            node = .number(key)
        }
        else if key.allSatisfy({ $0.isLetter }) { node = .variable(key) }
        else { node = .operatorSymbol(key) }
        insert(node)
    }

    public var snapshot: EditorSnapshot { EditorSnapshot(expression: expression, cursor: cursor) }

    private mutating func insertFraction() {
        let target = cursor.path.last?.slot
        let offset = cursor.position
        var numerator: [FormulaNode] = []
        if let target, target != .numerator, let source = cell(target), offset > 0 {
            let start = precedingAtomStart(in: source, before: offset)
            numerator = Array(source[start..<offset])
            replaceCell(target, with: Array(source[..<start]) + Array(source[offset...]))
            cursor.position = start
        } else if target == nil, offset > 0 {
            let start = precedingAtomStart(in: expression, before: offset)
            numerator = Array(expression[start..<offset])
            expression = Array(expression[..<start]) + Array(expression[offset...])
            cursor.position = start
        }
        let atom = cursor.position
        insert(.fraction(numerator, []))
        cursor.path.append(CursorPath(atom: atom, slot: numerator.isEmpty ? .numerator : .denominator))
        cursor.position = 0
    }

    private mutating func insertFunction(_ name: String) {
        let atom = cursor.position
        insert(.function(name, [], close: .ghost))
        cursor.path.append(CursorPath(atom: atom, slot: .argument))
        cursor.position = 0
    }

    private mutating func insert(_ node: FormulaNode) {
        var target = cell(cursor.path.last?.slot)
        if cursor.path.isEmpty { target = expression }
        guard var list = target else { return }
        let position = min(cursor.position, list.count)
        list.insert(node, at: min(cursor.position, list.count))
        if cursor.path.isEmpty { expression = list } else { replaceCell(cursor.path.last!.slot, with: list) }
        cursor.position = position + 1
    }

    private mutating func replaceGhostClose() -> Bool {
        guard let last = cursor.path.last, last.slot == .argument,
              let list = cell(last.slot), !list.isEmpty else { return false }
        guard let index = expression.indices.last,
              case let .function(name, argument, _) = expression[index] else { return false }
        expression[index] = .function(name, argument, close: .real)
        cursor.path.removeLast()
        cursor.position = expression.count
        return true
    }

    private func precedingAtomStart(in list: [FormulaNode], before offset: Int) -> Int {
        var start = offset
        while start > 0 {
            if case .operatorSymbol = list[start - 1] { break }
            start -= 1
        }
        return start
    }

    private func cell(_ cell: Cell?) -> [FormulaNode]? {
        guard let cell else { return expression }
        guard let node = expression.last else { return nil }
        switch (node, cell) {
        case let (.fraction(n, _), .numerator): return n
        case let (.fraction(_, d), .denominator): return d
        case let (.function(_, a, _), .argument): return a
        default: return nil
        }
    }

    private mutating func replaceCell(_ cell: Cell, with value: [FormulaNode]) {
        guard let index = expression.indices.last else { return }
        switch (expression[index], cell) {
        case let (.fraction(n, _), .denominator): expression[index] = .fraction(n, value)
        case let (.fraction(_, d), .numerator): expression[index] = .fraction(value, d)
        case let (.function(name, _, close), .argument): expression[index] = .function(name, value, close: close)
        default: break
        }
    }

    private mutating func appendToPreviousNumber(_ text: String) -> Bool {
        let target = cursor.path.last?.slot
        let list = cell(target) ?? []
        guard cursor.position > 0, cursor.position <= list.count,
              case let .number(previous) = list[cursor.position - 1],
              text != "." || !previous.contains(".") else { return false }
        var changed = list
        changed[cursor.position - 1] = .number(previous + text)
        if let target { replaceCell(target, with: changed) } else { expression = changed }
        return true
    }
}




