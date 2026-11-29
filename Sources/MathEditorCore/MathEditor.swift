import Foundation

public enum Cell: String, Codable, Equatable, Sendable {
    case numerator, denominator, argument, content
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
    case paren([FormulaNode], close: CloseState)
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
        case let .paren(content, _): MathIR.cell(content)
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
        if key == "left" { moveCursorLeft(); return }
        if key == "right" { moveCursorRight(); return }
        if key == "fraction" { insertFraction(); return }
        if ["sin", "cos", "tan", "log", "ln"].contains(key) { insertFunction(key); return }
        if key == "(" { insertParen(); return }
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
        let path = cursor.path
        let offset = cursor.position
        var numerator: [FormulaNode] = []
        if let target = path.last?.slot, target != .numerator, let source = cell(at: path), offset > 0 {
            let start = precedingAtomStart(in: source, before: offset)
            numerator = Array(source[start..<offset])
            replaceCell(at: path, with: Array(source[..<start]) + Array(source[offset...]))
            cursor.position = start
        } else if path.isEmpty, offset > 0 {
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

    private mutating func insertParen() {
        let atom = cursor.position
        insert(.paren([], close: .ghost))
        cursor.path.append(CursorPath(atom: atom, slot: .content))
        cursor.position = 0
    }

    private mutating func insert(_ node: FormulaNode) {
        guard var list = cell(at: cursor.path) else { return }
        let position = min(cursor.position, list.count)
        list.insert(node, at: min(cursor.position, list.count))
        if cursor.path.isEmpty { expression = list } else { replaceCell(at: cursor.path, with: list) }
        cursor.position = position + 1
    }

    private mutating func moveCursorLeft() {
        if cursor.path.count == 1, let step = cursor.path.last,
           step.slot == .numerator,
           let parent = cell(at: []), parent.indices.contains(step.atom),
           case let .fraction(numerator, _) = parent[step.atom],
           cursor.position == numerator.count {
            cursor.path = []
            cursor.position = step.atom
            return
        }
        if cursor.position > 0 {
            cursor.position -= 1
            return
        }
        guard cursor.path.count == 1, let step = cursor.path.last,
              let parent = cell(at: []), parent.indices.contains(step.atom) else { return }
        switch parent[step.atom] {
        case let .fraction(numerator, _) where step.slot == .denominator:
            cursor.path[0].slot = .numerator
            cursor.position = numerator.count
        case .fraction(_, _) where step.slot == .numerator:
            cursor.path = []
            cursor.position = step.atom
        case .function where step.slot == .argument:
            cursor.path = []
            cursor.position = step.atom
        case .paren where step.slot == .content:
            cursor.path = []
            cursor.position = step.atom
        default:
            break
        }
    }

    private mutating func moveCursorRight() {
        guard let current = cell(at: cursor.path) else { return }
        if cursor.position < current.count {
            cursor.position += 1
            return
        }
        guard cursor.path.count == 1, let step = cursor.path.last,
              let parent = cell(at: []), parent.indices.contains(step.atom) else { return }
        switch parent[step.atom] {
        case .fraction(_, _) where step.slot == .numerator:
            cursor.path[0].slot = .denominator
            cursor.position = 0
        case .fraction(_, _) where step.slot == .denominator:
            cursor.path = []
            cursor.position = step.atom + 1
        case .function where step.slot == .argument:
            cursor.path = []
            cursor.position = step.atom + 1
        case .paren where step.slot == .content:
            cursor.path = []
            cursor.position = step.atom + 1
        default:
            break
        }
    }

    private mutating func replaceGhostClose() -> Bool {
        for depth in cursor.path.indices.reversed() {
            let ownerPath = Array(cursor.path.prefix(depth))
            let owner = cursor.path[depth]
            guard var siblings = cell(at: ownerPath), siblings.indices.contains(owner.atom) else { continue }
            switch siblings[owner.atom] {
            case let .function(name, argument, .ghost):
                siblings[owner.atom] = .function(name, argument, close: .real)
            case let .paren(content, .ghost):
                siblings[owner.atom] = .paren(content, close: .real)
            default: continue
            }
            if ownerPath.isEmpty { expression = siblings }
            else { replaceCell(at: ownerPath, with: siblings) }
            cursor.path = ownerPath
            cursor.position = owner.atom + 1
            return true
        }
        return false
    }

    private func precedingAtomStart(in list: [FormulaNode], before offset: Int) -> Int {
        var start = offset
        while start > 0 {
            if case .operatorSymbol = list[start - 1] { break }
            start -= 1
        }
        return start
    }

    private func cell(at path: [CursorPath]) -> [FormulaNode]? {
        guard let first = path.first else { return expression }
        guard expression.indices.contains(first.atom), let child = childCell(expression[first.atom], slot: first.slot) else { return nil }
        return cell(child, following: Array(path.dropFirst()))
    }

    private func cell(_ nodes: [FormulaNode], following path: [CursorPath]) -> [FormulaNode]? {
        guard let next = path.first else { return nodes }
        guard nodes.indices.contains(next.atom), let child = childCell(nodes[next.atom], slot: next.slot) else { return nil }
        return cell(child, following: Array(path.dropFirst()))
    }

    private func childCell(_ node: FormulaNode, slot: Cell) -> [FormulaNode]? {
        switch (node, slot) {
        case let (.fraction(n, _), .numerator): return n
        case let (.fraction(_, d), .denominator): return d
        case let (.function(_, a, _), .argument): return a
        case let (.paren(content, _), .content): return content
        default: return nil
        }
    }

    private mutating func replaceCell(at path: [CursorPath], with value: [FormulaNode]) {
        guard !path.isEmpty else { expression = value; return }
        func replacing(_ nodes: inout [FormulaNode], path: ArraySlice<CursorPath>) {
            guard let step = path.first, nodes.indices.contains(step.atom) else { return }
            if path.count == 1 {
                switch (nodes[step.atom], step.slot) {
                case let (.fraction(_, denominator), .numerator): nodes[step.atom] = .fraction(value, denominator)
                case let (.fraction(numerator, _), .denominator): nodes[step.atom] = .fraction(numerator, value)
                case let (.function(name, _, close), .argument): nodes[step.atom] = .function(name, value, close: close)
                case let (.paren(_, close), .content): nodes[step.atom] = .paren(value, close: close)
                default: break
                }
                return
            }
            switch nodes[step.atom] {
            case let .fraction(numerator, denominator):
                if step.slot == .numerator {
                    var child = numerator; replacing(&child, path: path.dropFirst()); nodes[step.atom] = .fraction(child, denominator)
                } else if step.slot == .denominator {
                    var child = denominator; replacing(&child, path: path.dropFirst()); nodes[step.atom] = .fraction(numerator, child)
                }
            case let .function(name, argument, close) where step.slot == .argument:
                var child = argument; replacing(&child, path: path.dropFirst()); nodes[step.atom] = .function(name, child, close: close)
            case let .paren(content, close) where step.slot == .content:
                var child = content; replacing(&child, path: path.dropFirst()); nodes[step.atom] = .paren(child, close: close)
            default: break
            }
        }
        replacing(&expression, path: path[...])
    }

    private mutating func appendToPreviousNumber(_ text: String) -> Bool {
        let path = cursor.path
        let list = cell(at: path) ?? []
        guard cursor.position > 0, cursor.position <= list.count,
              case let .number(previous) = list[cursor.position - 1],
              text != "." || !previous.contains(".") else { return false }
        var changed = list
        changed[cursor.position - 1] = .number(previous + text)
        if path.isEmpty { expression = changed } else { replaceCell(at: path, with: changed) }
        return true
    }
}






