import Foundation

public enum Cell: String, Codable, Equatable, Sendable {
    case numerator, denominator, argument, content, base, exponent, index, radicand, lower, upper, body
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
    case power([FormulaNode], [FormulaNode])
    case radical(index: [FormulaNode]?, radicand: [FormulaNode])
    case log(base: [FormulaNode]?, argument: [FormulaNode])
    case integral(lower: [FormulaNode], upper: [FormulaNode], body: [FormulaNode], variable: String)
    case sum(lower: [FormulaNode], upper: [FormulaNode], body: [FormulaNode])
    case derivative(variable: String, body: [FormulaNode])
    case function(String, [FormulaNode], close: CloseState)
    case paren([FormulaNode], close: CloseState)
    case abs([FormulaNode], close: CloseState)
}

public struct EditorSnapshot: Codable, Equatable, Sendable {
    public var expression: [FormulaNode]
    public var cursor: Cursor
    public init(expression: [FormulaNode], cursor: Cursor) {
        self.expression = expression
        self.cursor = cursor
    }
}

public struct EditorSettings: Equatable, Sendable {
    public var operatorAutoExit: Bool
    public init(operatorAutoExit: Bool = false) {
        self.operatorAutoExit = operatorAutoExit
    }
}

public struct EditorSelection: Equatable, Sendable {
    public let path: [CursorPath]
    public let range: Range<Int>
}

/// Structural IR. Calculation applies operator semantics when evaluating a snapshot.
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
        case let .power(base, exponent): .call("power", [MathIR.cell(base), MathIR.cell(exponent)])
        case let .radical(index, radicand): .call("radical", [index.map(MathIR.cell) ?? .literal("2"), MathIR.cell(radicand)])
        case let .log(base, argument): .call("log", [base.map(MathIR.cell) ?? .hole, MathIR.cell(argument)])
        case let .integral(lower, upper, body, variable): .call("integral", [MathIR.cell(lower), MathIR.cell(upper), MathIR.cell(body), .symbol(variable)])
        case let .sum(lower, upper, body): .call("sum", [MathIR.cell(lower), MathIR.cell(upper), MathIR.cell(body)])
        case let .derivative(variable, body): .call("derivative", [.symbol(variable), MathIR.cell(body)])
        case let .paren(content, _): MathIR.cell(content)
        case let .abs(content, _): .call("abs", [MathIR.cell(content)])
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
    public var settings = EditorSettings()
    public private(set) var selection: EditorSelection?
    private var undoHistory: [EditorSnapshot] = []
    private var redoHistory: [EditorSnapshot] = []

    // ponytail: retain the specified 50-step window in memory; persistence is out of scope.
    private static let historyLimit = 50

    public init() {}

    public mutating func input(_ key: String) {
        guard key != "undo", key != "redo" else {
            if key == "undo" { undo() } else { redo() }
            return
        }
        if key == "left" || key == "right" {
            applyInput(key)
            return
        }
        let before = snapshot
        applyInput(key)
        guard snapshot != before else { return }
        undoHistory.append(before)
        if undoHistory.count > Self.historyLimit { undoHistory.removeFirst() }
        redoHistory.removeAll()
    }

    /// Replaces the formula as one undoable edit and places the cursor at the end.
    public mutating func replaceExpression(_ nodes: [FormulaNode]) {
        let before = snapshot
        expression = nodes
        cursor = Cursor(position: nodes.count)
        selection = nil
        guard snapshot != before else { return }
        undoHistory.append(before)
        if undoHistory.count > Self.historyLimit { undoHistory.removeFirst() }
        redoHistory.removeAll()
    }

    /// Inserts a structured operand at the cursor as one undoable edit.
    public mutating func insertOperand(_ node: FormulaNode) {
        let before = snapshot
        _ = selectedNodes(selection)
        selection = nil
        insert(node)
        guard snapshot != before else { return }
        undoHistory.append(before)
        if undoHistory.count > Self.historyLimit { undoHistory.removeFirst() }
        redoHistory.removeAll()
    }

    /// Inserts at a validated location as one edit, restoring the original
    /// expression and cursor if that edit is undone.
    @discardableResult
    public mutating func insertOperand(_ node: FormulaNode, at target: Cursor) -> Bool {
        let before = snapshot
        let previousSelection = selection
        guard moveCursor(to: target) else { return false }
        insert(node)
        guard snapshot.expression != before.expression else {
            restore(before)
            selection = previousSelection
            return false
        }
        undoHistory.append(before)
        if undoHistory.count > Self.historyLimit { undoHistory.removeFirst() }
        redoHistory.removeAll()
        return true
    }

    public mutating func undo() {
        guard let previous = undoHistory.popLast() else { return }
        redoHistory.append(snapshot)
        restore(previous)
    }

    public mutating func redo() {
        guard let next = redoHistory.popLast() else { return }
        undoHistory.append(snapshot)
        restore(next)
    }

    private mutating func restore(_ snapshot: EditorSnapshot) {
        expression = snapshot.expression
        cursor = snapshot.cursor
        selection = nil
    }

    private mutating func applyInput(_ key: String) {
        guard !key.isEmpty else { return }
        let insertionPosition = selection?.path == cursor.path ? (selection?.range.lowerBound ?? cursor.position) : cursor.position
        if key == ".", let list = cell(at: cursor.path) {
            for position in [cursor.position, insertionPosition] where position > 0 && position <= list.count {
                if case let .number(previous) = list[position - 1], previous.contains(".") { return }
            }
        }
        if key == "ac" {
            expression = []
            cursor = Cursor()
            selection = nil
            return
        }
        let selected = selection
        selection = nil
        if key == "left" || key == "right" {
            if let selected, selected.path == cursor.path {
                cursor.position = key == "left" ? selected.range.lowerBound : selected.range.upperBound
            } else if key == "left" {
                moveCursorLeft()
            } else {
                moveCursorRight()
            }
            return
        }
        if key == "backspace" {
            if selectedNodes(selected) == nil { deleteBackward() }
            return
        }
        // These keys wrap the selected nodes; a closing delimiter only navigates.
        if !["fraction", "pow", "sq", "reciprocal", "sqrt", "(", ")"].contains(key) {
            _ = selectedNodes(selected)
        }
        if key == "neg" { insert(.operatorSymbol("-")); return }
        if key == "fraction" { insertFraction(selection: selected); return }
        if key == "nPr" || key == "nCr" || key == "mod" {
            insert(.operatorSymbol(key))
            return
        }
        if key == "times10pow" {
            insert(.operatorSymbol("*"))
            insertStructured(.power([.number("10")], []), active: .exponent)
            return
        }
        if key == "exp_e" || key == "exp_10" {
            let base: FormulaNode = key == "exp_e" ? .variable("e") : .number("10")
            insertStructured(.power([base], []), active: .exponent)
            return
        }
        if key == "pow" || key == "sq" || key == "reciprocal" {
            let exponent: [FormulaNode]?
            switch key {
            case "sq": exponent = [.number("2")]
            case "reciprocal": exponent = [.operatorSymbol("-"), .number("1")]
            default: exponent = nil
            }
            insertPower(exponent: exponent, selection: selected)
            return
        }
        if key == "sqrt" || key == "nthroot" { insertRadical(indexed: key == "nthroot", selection: selected); return }
        if key == "log_a" || key == "ln" { insertLog(hasBase: key == "log_a"); return }
        if key == "integral" { insertStructured(.integral(lower: [], upper: [], body: [], variable: "x"), active: .lower); return }
        if key == "sum" { insertStructured(.sum(lower: [], upper: [], body: []), active: .lower); return }
        if key == "derivative" { insertStructured(.derivative(variable: "x", body: []), active: .body); return }
        if key == "abs" {
            if !replaceGhostClose(absoluteOnly: true) { insertAbs() }
            return
        }
        if ["sin", "cos", "tan", "asin", "acos", "atan", "sinh", "cosh", "tanh", "asinh", "acosh", "atanh", "log", "ln"].contains(key) { insertFunction(key); return }
        if key == "(" { insertParen(selection: selected); return }
        if key == ")" { _ = replaceGhostClose(); return }
        if settings.operatorAutoExit, cursor.path.count > 0, ["+", "-", "*", "/"].contains(key) {
            exitCurrentCell()
        }
        let node: FormulaNode
        if key.allSatisfy(\.isNumber) || key == "." {
            if appendToPreviousNumber(key) { return }
            node = .number(key)
        }
        else if key.allSatisfy({ $0.isLetter }) { node = .variable(key) }
        else { node = .operatorSymbol(key) }
        insert(node)
    }

    public var isEditingSummationLowerBound: Bool {
        for (depth, step) in cursor.path.enumerated() where step.slot == .lower {
            guard let parent = cell(at: Array(cursor.path.prefix(depth))),
                  parent.indices.contains(step.atom) else { continue }
            if case .sum = parent[step.atom] { return true }
        }
        return false
    }

    public var snapshot: EditorSnapshot { EditorSnapshot(expression: expression, cursor: cursor) }

    @discardableResult
    public mutating func select(range: Range<Int>, in path: [CursorPath] = []) -> Bool {
        selection = nil
        guard let list = cell(at: path), range.lowerBound >= 0, range.upperBound <= list.count,
              !range.isEmpty else { return false }
        selection = EditorSelection(path: path, range: range)
        cursor.path = path
        cursor.position = range.upperBound
        return true
    }

    /// Select whole atoms within one cell, retaining the focus endpoint as the cursor.
    @discardableResult
    public mutating func select(from anchor: Cursor, to focus: Cursor) -> Bool {
        guard anchor.path == focus.path, let list = cell(at: anchor.path),
              (0...list.count).contains(anchor.position),
              (0...list.count).contains(focus.position) else { return false }
        let lower = min(anchor.position, focus.position)
        let upper = max(anchor.position, focus.position)
        selection = lower == upper ? nil : EditorSelection(path: anchor.path, range: lower..<upper)
        cursor = focus
        return true
    }

    // ponytail: cursor-only placement bypasses undoHistory/redoHistory per M1 P3-05 & SPEC §4.7.
    @discardableResult
    public mutating func moveCursor(to target: Cursor) -> Bool {
        guard let list = cell(at: target.path),
              target.position >= 0,
              target.position <= list.count else { return false }
        selection = nil
        cursor = target
        return true
    }

    public func cursorByStepping(from origin: Cursor, delta: Int) -> Cursor {
        var copy = self
        guard copy.moveCursor(to: origin) else { return cursor }
        var remaining = delta.magnitude
        while remaining > 0 {
            let previous = copy.cursor
            if delta < 0 { copy.moveCursorLeft() } else { copy.moveCursorRight() }
            if copy.cursor == previous { break }
            remaining -= 1
        }
        return copy.cursor
    }

    private mutating func insertFraction(selection: EditorSelection?) {
        if let selected = selectedNodes(selection) {
            let atom = selected.atom
            insert(.fraction(selected.nodes, []))
            cursor.path.append(CursorPath(atom: atom, slot: .denominator))
            cursor.position = 0
            return
        }
        let path = cursor.path
        let offset = cursor.position
        var numerator: [FormulaNode] = []
        if let source = cell(at: path),
           path.last?.slot != .numerator,
           let range = precedingOperandRange(in: source, before: offset) {
            numerator = Array(source[range])
            let remaining = Array(source[..<range.lowerBound]) + Array(source[offset...])
            if path.isEmpty { expression = remaining } else { replaceCell(at: path, with: remaining) }
            cursor.position = range.lowerBound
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

    private mutating func insertStructured(_ node: FormulaNode, active: Cell) {
        let atom = cursor.position
        insert(node)
        cursor.path.append(CursorPath(atom: atom, slot: active))
        cursor.position = 0
    }

    private mutating func insertPower(exponent: [FormulaNode]?, selection: EditorSelection?) {
        if let selected = selectedNodes(selection) {
            let atom = selected.atom
            insert(.power(selected.nodes, exponent ?? []))
            if exponent != nil { return }
            cursor.path.append(CursorPath(atom: atom, slot: .exponent))
            cursor.position = 0
            return
        }
        var base: [FormulaNode] = []
        if let list = cell(at: cursor.path),
           let range = precedingOperandRange(in: list, before: cursor.position) {
            base = Array(list[range])
            let rest = Array(list[..<range.lowerBound]) + Array(list[cursor.position...])
            if cursor.path.isEmpty { expression = rest } else { replaceCell(at: cursor.path, with: rest) }
            cursor.position = range.lowerBound
        }
        let atom = cursor.position
        insert(.power(base, exponent ?? []))
        if exponent != nil { return }
        cursor.path.append(CursorPath(atom: atom, slot: .exponent))
        cursor.position = 0
    }

    private mutating func insertRadical(indexed: Bool, selection: EditorSelection?) {
        if !indexed, let selected = selectedNodes(selection) {
            let atom = selected.atom
            insert(.radical(index: nil, radicand: selected.nodes))
            cursor.path.append(CursorPath(atom: atom, slot: .radicand))
            cursor.position = selected.nodes.count
            return
        }
        let atom = cursor.position
        insert(.radical(index: indexed ? [] : nil, radicand: []))
        cursor.path.append(CursorPath(atom: atom, slot: .radicand))
        cursor.position = 0
    }

    private mutating func insertLog(hasBase: Bool) {
        let atom = cursor.position
        insert(.log(base: hasBase ? [] : nil, argument: []))
        cursor.path.append(CursorPath(atom: atom, slot: hasBase ? .base : .argument))
        cursor.position = 0
    }

    private mutating func insertAbs() {
        let atom = cursor.position
        insert(.abs([], close: .ghost))
        cursor.path.append(CursorPath(atom: atom, slot: .content))
        cursor.position = 0
    }

    private mutating func insertParen(selection: EditorSelection?) {
        if let selected = selectedNodes(selection) {
            insert(.paren(selected.nodes, close: .real))
            return
        }
        let atom = cursor.position
        insert(.paren([], close: .ghost))
        cursor.path.append(CursorPath(atom: atom, slot: .content))
        cursor.position = 0
    }

    private mutating func deleteBackward() {
        guard let list = cell(at: cursor.path) else { return }
        if list.isEmpty, cursor.position == 0, unwrapEmptyStructure() { return }
        guard cursor.position > 0, cursor.position <= list.count else { return }
        var changed = list
        if case let .number(text) = changed[cursor.position - 1], text.count > 1 {
            changed[cursor.position - 1] = .number(String(text.dropLast()))
        } else {
            changed.remove(at: cursor.position - 1)
            cursor.position -= 1
        }
        if cursor.path.isEmpty { expression = changed } else { replaceCell(at: cursor.path, with: changed) }
    }

    private mutating func unwrapEmptyStructure() -> Bool {
        guard let step = cursor.path.last else { return false }
        let parentPath = Array(cursor.path.dropLast())
        guard var parent = cell(at: parentPath), parent.indices.contains(step.atom) else { return false }
        let restored: [FormulaNode]
        switch (parent[step.atom], step.slot) {
        case let (.fraction(numerator, denominator), .denominator) where denominator.isEmpty:
            restored = numerator
        case let (.power(base, exponent), .exponent) where exponent.isEmpty:
            restored = base
        case let (.function(_, argument, _), .argument) where argument.isEmpty:
            restored = []
        case let (.radical(_, radicand), .radicand) where radicand.isEmpty:
            restored = []
        case let (.paren(content, _), .content) where content.isEmpty:
            restored = []
        case let (.abs(content, _), .content) where content.isEmpty:
            restored = []
        default:
            return false
        }
        parent.replaceSubrange(step.atom...step.atom, with: restored)
        if parentPath.isEmpty { expression = parent } else { replaceCell(at: parentPath, with: parent) }
        cursor.path = parentPath
        cursor.position = step.atom + restored.count
        return true
    }

    private mutating func selectedNodes(_ selected: EditorSelection?) -> (atom: Int, nodes: [FormulaNode])? {
        guard let selected, selected.path == cursor.path, let list = cell(at: selected.path),
              selected.range.lowerBound >= 0, selected.range.upperBound <= list.count else { return nil }
        let nodes = Array(list[selected.range])
        guard !nodes.isEmpty else { return nil }
        let before = Array(list[..<selected.range.lowerBound])
        let after = Array(list[selected.range.upperBound...])
        let atom = selected.range.lowerBound
        let changed = before + after
        if selected.path.isEmpty { expression = changed } else { replaceCell(at: selected.path, with: changed) }
        cursor.path = selected.path
        cursor.position = atom
        return (atom, nodes)
    }

    private mutating func exitCurrentCell() {
        guard let step = cursor.path.last else { return }
        cursor.path.removeLast()
        cursor.position = step.atom + 1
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
        guard let step = cursor.path.last,
              let parent = cell(at: Array(cursor.path.dropLast())), parent.indices.contains(step.atom) else { return }
        let slots = orderedSlots(for: parent[step.atom])
        guard let index = slots.firstIndex(of: step.slot) else { return }
        if index > 0 {
            cursor.path[cursor.path.count - 1].slot = slots[index - 1]
            cursor.position = cell(at: cursor.path)?.count ?? 0
        } else {
            cursor.path.removeLast()
            cursor.position = step.atom
        }
    }

    private mutating func moveCursorRight() {
        guard let current = cell(at: cursor.path) else { return }
        if cursor.position < current.count {
            cursor.position += 1
            return
        }
        guard let step = cursor.path.last,
              let parent = cell(at: Array(cursor.path.dropLast())), parent.indices.contains(step.atom) else { return }
        let slots = orderedSlots(for: parent[step.atom])
        guard let index = slots.firstIndex(of: step.slot) else { return }
        if index + 1 < slots.count {
            cursor.path[cursor.path.count - 1].slot = slots[index + 1]
            cursor.position = 0
        } else {
            cursor.path.removeLast()
            cursor.position = step.atom + 1
        }
    }

    private mutating func replaceGhostClose(absoluteOnly: Bool = false) -> Bool {
        for depth in cursor.path.indices.reversed() {
            let ownerPath = Array(cursor.path.prefix(depth))
            let owner = cursor.path[depth]
            guard var siblings = cell(at: ownerPath), siblings.indices.contains(owner.atom) else { continue }
            switch siblings[owner.atom] {
            case let .function(name, argument, .ghost) where !absoluteOnly:
                siblings[owner.atom] = .function(name, argument, close: .real)
            case let .paren(content, .ghost) where !absoluteOnly:
                siblings[owner.atom] = .paren(content, close: .real)
            case let .abs(content, .ghost):
                siblings[owner.atom] = .abs(content, close: .real)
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

    private func precedingOperandRange(in nodes: [FormulaNode], before offset: Int) -> Range<Int>? {
        guard offset > 0, offset <= nodes.count else { return nil }
        var start = offset - 1
        while nodes[start] == .operatorSymbol("%") || nodes[start] == .operatorSymbol("!") {
            guard start > 0 else { return nil }
            start -= 1
        }
        guard isCompletePrecedingAtom(nodes[start]) else { return nil }
        return start..<offset
    }

    private func isCompletePrecedingAtom(_ node: FormulaNode) -> Bool {
        func complete(_ nodes: [FormulaNode]) -> Bool {
            guard !nodes.isEmpty else { return false }
            var expectsOperand = true
            for node in nodes {
                if case let .operatorSymbol(symbol) = node {
                    switch symbol {
                    case "+", "-": expectsOperand = true
                    case "*", "/", "mod", "nPr", "nCr":
                        guard !expectsOperand else { return false }
                        expectsOperand = true
                    case "%", "!":
                        guard !expectsOperand else { return false }
                    default: return false
                    }
                } else {
                    guard isCompletePrecedingAtom(node) else { return false }
                    expectsOperand = false
                }
            }
            return !expectsOperand
        }
        switch node {
        case .number, .variable, .function, .paren, .abs:
            return true
        case .operatorSymbol:
            return false
        case let .fraction(numerator, denominator), let .power(numerator, denominator):
            return complete(numerator) && complete(denominator)
        case let .radical(index, radicand):
            return complete(radicand) && (index == nil || complete(index!))
        case let .log(base, argument):
            return complete(argument) && (base == nil || complete(base!))
        case let .integral(lower, upper, body, _):
            return complete(lower) && complete(upper) && complete(body)
        case let .sum(lower, upper, body):
            guard lower.count >= 3, case .variable = lower[0], lower[1] == .operatorSymbol("=") else { return false }
            return complete(Array(lower.dropFirst(2))) && complete(upper) && complete(body)
        case let .derivative(_, body):
            return complete(body)
        }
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
        case let (.abs(content, _), .content): return content
        case let (.power(base, _), .base): return base
        case let (.power(_, exponent), .exponent): return exponent
        case let (.radical(index?, _), .index): return index
        case let (.radical(_, radicand), .radicand): return radicand
        case let (.log(base?, _), .base): return base
        case let (.log(_, argument), .argument): return argument
        case let (.integral(lower, _, _, _), .lower), let (.sum(lower, _, _), .lower): return lower
        case let (.integral(_, upper, _, _), .upper), let (.sum(_, upper, _), .upper): return upper
        case let (.integral(_, _, body, _), .body), let (.sum(_, _, body), .body), let (.derivative(_, body), .body): return body
        default: return nil
        }
    }

    private func orderedSlots(for node: FormulaNode) -> [Cell] {
        switch node {
        case .fraction: return [.numerator, .denominator]
        case .power: return [.base, .exponent]
        case let .radical(index, _): return index == nil ? [.radicand] : [.index, .radicand]
        case let .log(base, _): return base == nil ? [.argument] : [.base, .argument]
        case .integral, .sum: return [.lower, .upper, .body]
        case .derivative: return [.body]
        case .function: return [.argument]
        case .paren, .abs: return [.content]
        default: return []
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
                case let (.abs(_, close), .content): nodes[step.atom] = .abs(value, close: close)
                case let (.power(_, exponent), .base): nodes[step.atom] = .power(value, exponent)
                case let (.power(base, _), .exponent): nodes[step.atom] = .power(base, value)
                case let (.radical(_, radicand), .index): nodes[step.atom] = .radical(index: value, radicand: radicand)
                case let (.radical(index, _), .radicand): nodes[step.atom] = .radical(index: index, radicand: value)
                case let (.log(_, argument), .base): nodes[step.atom] = .log(base: value, argument: argument)
                case let (.log(base, _), .argument): nodes[step.atom] = .log(base: base, argument: value)
                case let (.integral(_, upper, body, variable), .lower): nodes[step.atom] = .integral(lower: value, upper: upper, body: body, variable: variable)
                case let (.integral(lower, _, body, variable), .upper): nodes[step.atom] = .integral(lower: lower, upper: value, body: body, variable: variable)
                case let (.integral(lower, upper, _, variable), .body): nodes[step.atom] = .integral(lower: lower, upper: upper, body: value, variable: variable)
                case let (.sum(_, upper, body), .lower): nodes[step.atom] = .sum(lower: value, upper: upper, body: body)
                case let (.sum(lower, _, body), .upper): nodes[step.atom] = .sum(lower: lower, upper: value, body: body)
                case let (.sum(lower, upper, _), .body): nodes[step.atom] = .sum(lower: lower, upper: upper, body: value)
                case let (.derivative(variable, _), .body): nodes[step.atom] = .derivative(variable: variable, body: value)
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
            case let .abs(content, close) where step.slot == .content:
                var child = content; replacing(&child, path: path.dropFirst()); nodes[step.atom] = .abs(child, close: close)
            case let .power(base, exponent):
                if step.slot == .base { var child = base; replacing(&child, path: path.dropFirst()); nodes[step.atom] = .power(child, exponent) }
                else if step.slot == .exponent { var child = exponent; replacing(&child, path: path.dropFirst()); nodes[step.atom] = .power(base, child) }
            case let .radical(index, radicand):
                if step.slot == .index, var child = index { replacing(&child, path: path.dropFirst()); nodes[step.atom] = .radical(index: child, radicand: radicand) }
                else if step.slot == .radicand { var child = radicand; replacing(&child, path: path.dropFirst()); nodes[step.atom] = .radical(index: index, radicand: child) }
            case let .log(base, argument):
                if step.slot == .base, var child = base { replacing(&child, path: path.dropFirst()); nodes[step.atom] = .log(base: child, argument: argument) }
                else if step.slot == .argument { var child = argument; replacing(&child, path: path.dropFirst()); nodes[step.atom] = .log(base: base, argument: child) }
            case let .integral(lower, upper, body, variable):
                switch step.slot {
                case .lower: var child = lower; replacing(&child, path: path.dropFirst()); nodes[step.atom] = .integral(lower: child, upper: upper, body: body, variable: variable)
                case .upper: var child = upper; replacing(&child, path: path.dropFirst()); nodes[step.atom] = .integral(lower: lower, upper: child, body: body, variable: variable)
                case .body: var child = body; replacing(&child, path: path.dropFirst()); nodes[step.atom] = .integral(lower: lower, upper: upper, body: child, variable: variable)
                default: break
                }
            case let .sum(lower, upper, body):
                switch step.slot {
                case .lower: var child = lower; replacing(&child, path: path.dropFirst()); nodes[step.atom] = .sum(lower: child, upper: upper, body: body)
                case .upper: var child = upper; replacing(&child, path: path.dropFirst()); nodes[step.atom] = .sum(lower: lower, upper: child, body: body)
                case .body: var child = body; replacing(&child, path: path.dropFirst()); nodes[step.atom] = .sum(lower: lower, upper: upper, body: child)
                default: break
                }
            case let .derivative(variable, body) where step.slot == .body:
                var child = body; replacing(&child, path: path.dropFirst()); nodes[step.atom] = .derivative(variable: variable, body: child)
            default: break
            }
        }
        replacing(&expression, path: path[...])
    }

    private mutating func appendToPreviousNumber(_ text: String) -> Bool {
        let path = cursor.path
        let list = cell(at: path) ?? []
        guard cursor.position > 0, cursor.position <= list.count,
              case let .number(previous) = list[cursor.position - 1] else { return false }
        if text == "." && previous.contains(".") { return true }
        var changed = list
        changed[cursor.position - 1] = .number(previous + text)
        if path.isEmpty { expression = changed } else { replaceCell(at: path, with: changed) }
        return true
    }
}






