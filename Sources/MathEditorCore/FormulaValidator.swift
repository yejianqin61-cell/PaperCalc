/// A calculation diagnostic and the cursor location relevant to it.
public struct FormulaDiagnostic: Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case missingOperand, zeroDenominator, zeroDivisor, invalidDomain, tooComplex, ambiguousNegativePower, nestedPower }
    public enum Severity: Equatable, Sendable { case l1, l2, l3 }
    public let kind: Kind
    public let cursor: Cursor
    public var severity: Severity {
        switch kind {
        case .invalidDomain: .l2
        case .ambiguousNegativePower, .nestedPower: .l3
        default: .l1
        }
    }
    public var blocksCalculation: Bool { severity == .l1 || severity == .l2 }
    public var message: String {
        switch kind {
        case .missingOperand: return "请补齐算式"
        case .zeroDenominator: return "分母不能为零"
        case .zeroDivisor: return "除数不能为零"
        case .invalidDomain: return "超出实数定义域"
        case .tooComplex: return "算式过于复杂"
        case .ambiguousNegativePower: return "负号在幂外，使用括号可明确底数"
        case .nestedPower: return "连续幂按从右向左计算，可用括号明确顺序"
        }
    }
}

public enum FormulaValidator {
    /// Iterative preflight covers every node type before recursive parsing or substitution.
    private static func complexityDiagnostic(_ snapshot: EditorSnapshot) -> FormulaDiagnostic? {
        struct Frame {
            let nodes: [FormulaNode]
            let path: [CursorPath]
            let depth: Int
        }
        var pending = [Frame(nodes: snapshot.expression, path: [], depth: 0)]
        var visited = 0
        while let frame = pending.popLast() {
            if frame.depth >= 64 {
                return FormulaDiagnostic(kind: .tooComplex, cursor: Cursor(path: frame.path, position: 0))
            }
            for (index, node) in frame.nodes.enumerated() {
                visited += 1
                if visited > 4096 {
                    return FormulaDiagnostic(kind: .tooComplex, cursor: Cursor(path: frame.path, position: index))
                }
                func child(_ nodes: [FormulaNode], _ slot: Cell) {
                    pending.append(Frame(nodes: nodes, path: frame.path + [CursorPath(atom: index, slot: slot)], depth: frame.depth + 1))
                }
                func tooLong(_ text: String) -> Bool { text.utf8.prefix(8193).count > 8192 }
                switch node {
                case let .number(text), let .variable(text), let .operatorSymbol(text):
                    if tooLong(text) { return FormulaDiagnostic(kind: .tooComplex, cursor: Cursor(path: frame.path, position: index)) }
                case let .fraction(a, b): child(a, .numerator); child(b, .denominator)
                case let .power(a, b): child(a, .base); child(b, .exponent)
                case let .radical(index, radicand):
                    if let index { child(index, .index) }
                    child(radicand, .radicand)
                case let .log(base, argument):
                    if let base { child(base, .base) }
                    child(argument, .argument)
                case let .function(name, argument, _):
                    if tooLong(name) { return FormulaDiagnostic(kind: .tooComplex, cursor: Cursor(path: frame.path, position: index)) }
                    child(argument, .argument)
                case let .paren(content, _), let .abs(content, _): child(content, .content)
                case let .integral(lower, upper, body, variable):
                    if tooLong(variable) { return FormulaDiagnostic(kind: .tooComplex, cursor: Cursor(path: frame.path, position: index)) }
                    child(lower, .lower); child(upper, .upper); child(body, .body)
                case let .sum(lower, upper, body): child(lower, .lower); child(upper, .upper); child(body, .body)
                case let .derivative(variable, body):
                    if tooLong(variable) { return FormulaDiagnostic(kind: .tooComplex, cursor: Cursor(path: frame.path, position: index)) }
                    child(body, .body)
                }
            }
        }
        return nil
    }

    /// Iterative preflight for clients that must avoid traversing oversized trees.
    public static func isWithinComplexityLimits(_ snapshot: EditorSnapshot) -> Bool {
        complexityDiagnostic(snapshot) == nil
    }

    public static func validate(_ snapshot: EditorSnapshot, degrees: Bool = true, bindings: [String: String] = [:]) -> [FormulaDiagnostic] {
        if let diagnostic = complexityDiagnostic(snapshot) { return [diagnostic] }
        var diagnostics: [FormulaDiagnostic] = []
        var warnings: [FormulaDiagnostic] = []
        func add(_ kind: FormulaDiagnostic.Kind, path: [CursorPath], position: Int) {
            guard diagnostics.count < 32 else { return }
            diagnostics.append(FormulaDiagnostic(kind: kind, cursor: Cursor(path: path, position: position)))
        }
        struct Literal {
            let negative: Bool
            let isZero: Bool
            let isInteger: Bool
            let integerKnown: Bool
            let isOne: Bool
            let lastDigit: Int
            let integerDigits: String
            let magnitudeToOne: Int
        }
        func literal(_ nodes: [FormulaNode], depth: Int = 0) -> Literal? {
            guard depth < 8 else { return nil }
            if nodes.count == 1, case let .paren(content, _) = nodes[0] { return literal(content, depth: depth + 1) }
            if nodes.count == 1, case let .variable(name) = nodes[0], CalculationVariableStore.validName(name),
               let bound = bindings[name], CalculationVariableStore.validExactValue(bound) {
                let negative = bound.hasPrefix("-")
                let unsigned = negative ? String(bound.dropFirst()) : bound
                let parts = unsigned.split(separator: "/", omittingEmptySubsequences: false)
                if parts.count == 2 {
                    let numerator: [FormulaNode] = negative ? [.operatorSymbol("-"), .number(String(parts[0]))] : [.number(String(parts[0]))]
                    return literal([.fraction(numerator, [.number(String(parts[1]))])], depth: depth + 1)
                }
                let resolved: [FormulaNode] = negative ? [.operatorSymbol("-"), .number(unsigned)] : [.number(unsigned)]
                return literal(resolved, depth: depth + 1)
            }
            if nodes.count == 1, case let .fraction(top, bottom) = nodes[0],
               let numerator = literal(top, depth: depth + 1), let denominator = literal(bottom, depth: depth + 1),
               numerator.integerKnown, numerator.isInteger, denominator.integerKnown, denominator.isInteger,
               !denominator.isZero {
                let a = numerator.integerDigits, b = denominator.integerDigits
                let comparison = a.count == b.count ? (a == b ? 0 : a < b ? -1 : 1) : (a.count < b.count ? -1 : 1)
                let negative = !numerator.isZero && (numerator.negative != denominator.negative)
                let boundedA = a.count <= 20 ? UInt64(a) : nil
                let boundedB = b.count <= 20 ? UInt64(b) : nil
                let divisible = boundedA.flatMap { x in boundedB.map { x % $0 == 0 } }
                let whole = denominator.integerDigits == "1" || numerator.isZero || comparison == 0 || divisible == true
                let integerKnown = whole || comparison < 0 || divisible != nil
                let digits = denominator.integerDigits == "1" ? a : numerator.isZero ? "0" : comparison == 0 ? "1" :
                    (divisible == true ? String(boundedA! / boundedB!) : "0")
                return Literal(negative: negative, isZero: numerator.isZero, isInteger: whole,
                               integerKnown: integerKnown, isOne: !negative && comparison == 0,
                               lastDigit: Int(digits.utf8.last! - 48), integerDigits: digits, magnitudeToOne: comparison)
            }
            if nodes.count >= 2, nodes.dropLast().allSatisfy({ $0 == .operatorSymbol("-") || $0 == .operatorSymbol("+") }) {
                guard let value = literal([nodes[nodes.count - 1]], depth: depth + 1) else { return nil }
                let toggles = nodes.dropLast().reduce(false) { $1 == .operatorSymbol("-") ? !$0 : $0 }
                let negative = toggles && !value.isZero ? !value.negative : value.negative
                return Literal(negative: negative, isZero: value.isZero, isInteger: value.isInteger,
                               integerKnown: value.integerKnown, isOne: !negative && value.magnitudeToOne == 0,
                               lastDigit: value.lastDigit, integerDigits: value.integerDigits, magnitudeToOne: value.magnitudeToOne)
            }
            guard nodes.count == 1, case let .number(text) = nodes[0], !text.isEmpty,
                  text.utf8.allSatisfy({ (48...57).contains($0) || $0 == 46 }),
                  text.utf8.contains(where: { (48...57).contains($0) }) else { return nil }
            let parts = text.split(separator: ".", omittingEmptySubsequences: false)
            guard parts.count <= 2 else { return nil }
            let whole = String(parts[0])
            let fraction = parts.count == 2 ? String(parts[1]) : ""
            let isZero = text.utf8.allSatisfy { $0 == 48 || $0 == 46 }
            let isInteger = fraction.utf8.allSatisfy { $0 == 48 }
            let stripped = whole.drop(while: { $0 == "0" })
            let lastDigit = whole.utf8.last.map { Int($0 - 48) } ?? 0
            let magnitudeToOne: Int
            if stripped.isEmpty { magnitudeToOne = -1 }
            else if stripped == "1" { magnitudeToOne = isInteger ? 0 : 1 }
            else { magnitudeToOne = 1 }
            return Literal(negative: false, isZero: isZero, isInteger: isInteger, integerKnown: true,
                           isOne: isInteger && stripped == "1", lastDigit: lastDigit,
                           integerDigits: stripped.isEmpty ? "0" : String(stripped), magnitudeToOne: magnitudeToOne)
        }
        func zero(_ nodes: [FormulaNode], depth: Int = 0) -> Bool {
            guard depth < 8 else { return false }
            if literal(nodes)?.isZero == true { return true }
            if nodes.count == 1, case let .paren(content, _) = nodes[0] { return zero(content, depth: depth + 1) }
            if nodes.count == 1, case let .power(base, exponent) = nodes[0],
               let value = literal(exponent), value.integerKnown, value.isInteger,
               !value.negative, !value.isZero {
                return zero(base, depth: depth + 1)
            }
            var end = nodes.count
            while end > 0 && nodes[end - 1] == .operatorSymbol("%") { end -= 1 }
            if end < nodes.count { return zero(Array(nodes[..<end]), depth: depth + 1) }
            var start = 0
            while start < nodes.count && (nodes[start] == .operatorSymbol("-") || nodes[start] == .operatorSymbol("+")) { start += 1 }
            return start > 0 && zero(Array(nodes[start...]), depth: depth + 1)
        }
        // Keep this bounded: validation runs on every edit and may inspect untrusted snapshots.
        func piNodes(_ nodes: [FormulaNode], depth: Int, budget: inout Int) -> [FormulaNode]? {
            guard depth < 32 else { return nil }
            var result: [FormulaNode] = []
            for node in nodes {
                guard budget > 0 else { return nil }
                budget -= 1
                switch node {
                case let .number(text):
                    guard text.utf8.count <= 128 else { return nil }
                    result.append(node)
                case let .variable(name) where name == "pi" || name == "π": result.append(node)
                case let .variable(name):
                    guard CalculationVariableStore.validName(name), let text = bindings[name],
                          CalculationVariableStore.validExactValue(text) else { return nil }
                    let negative = text.hasPrefix("-")
                    let unsigned = negative ? String(text.dropFirst()) : text
                    let parts = unsigned.split(separator: "/", omittingEmptySubsequences: false)
                    let value: FormulaNode = parts.count == 1 ? .number(String(parts[0])) :
                        .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
                    result.append(.paren(negative ? [.operatorSymbol("-"), value] : [value], close: .real))
                case let .operatorSymbol(op):
                    guard ["+", "-", "*", "/", "!", "%"].contains(op) else { return nil }
                    result.append(node)
                case let .fraction(top, bottom):
                    guard let a = piNodes(top, depth: depth + 1, budget: &budget),
                          let b = piNodes(bottom, depth: depth + 1, budget: &budget) else { return nil }
                    result.append(.fraction(a, b))
                case let .paren(content, close):
                    guard let value = piNodes(content, depth: depth + 1, budget: &budget) else { return nil }
                    result.append(.paren(value, close: close))
                case let .power(base, exponent):
                    guard let a = piNodes(base, depth: depth + 1, budget: &budget),
                          let b = piNodes(exponent, depth: depth + 1, budget: &budget) else { return nil }
                    result.append(.power(a, b))
                default: return nil
                }
            }
            return result
        }
        func isRadianTangentPole(_ argument: [FormulaNode]) -> Bool {
            var budget = 128
            guard let nodes = piNodes(argument, depth: 0, budget: &budget),
                  let coefficient = try? ExactCalculation.piMultiple(for: EditorSnapshot(expression: nodes, cursor: Cursor())) else { return false }
            return coefficient.isOddHalfInteger
        }
        func hasEvenReducedDenominator(_ nodes: [FormulaNode]) -> Bool {
            guard literal(nodes) != nil else { return false }
            var budget = 128
            guard let resolved = piNodes(nodes, depth: 0, budget: &budget),
                  let value = try? ExactCalculation.value(for: EditorSnapshot(expression: resolved, cursor: Cursor())) else { return false }
            return value.hasEvenDenominator
        }
        func walk(_ nodes: [FormulaNode], path: [CursorPath], required: Bool, depth: Int) {
            guard depth < 64, diagnostics.count < 32 else { return }
            if nodes.isEmpty {
                if required { add(.missingOperand, path: path, position: 0) }
                return
            }
            // Unknown operators remain the parser's responsibility; do not guess their arity.
            var expectsOperand: Bool? = true
            var syntaxReported = false
            for (index, node) in nodes.enumerated() {
                guard case let .operatorSymbol(op) = node else { expectsOperand = false; continue }
                switch op {
                case "+", "-": expectsOperand = true
                case "*", "/", "mod", "nPr", "nCr":
                    if expectsOperand == true && !syntaxReported {
                        add(.missingOperand, path: path, position: index)
                        syntaxReported = true
                    }
                    expectsOperand = true
                case "!", "%":
                    if expectsOperand == true && !syntaxReported {
                        add(.missingOperand, path: path, position: index)
                        syntaxReported = true
                    }
                default: expectsOperand = nil
                }
            }
            if expectsOperand == true && !syntaxReported {
                add(.missingOperand, path: path, position: nodes.count)
            }
            func rightLiteral(after operation: Int) -> (value: Literal, position: Int)? {
                var position = operation + 1
                guard position < nodes.count else { return nil }
                var negative = false
                while position < nodes.count && (nodes[position] == .operatorSymbol("-") || nodes[position] == .operatorSymbol("+")) {
                    if nodes[position] == .operatorSymbol("-") { negative.toggle() }
                    position += 1
                }
                guard position < nodes.count else { return nil }
                let next = position + 1
                if next < nodes.count && [FormulaNode.operatorSymbol("!"), .operatorSymbol("%"), .operatorSymbol("nPr"), .operatorSymbol("nCr")].contains(nodes[next]) { return nil }
                let prefix: [FormulaNode] = negative ? [.operatorSymbol("-")] : []
                guard let value = literal(prefix + [nodes[position]]) else { return nil }
                return (value, position)
            }
            func zeroRightOperand(after operation: Int) -> Int? {
                var operand = operation + 1
                while operand < nodes.count && (nodes[operand] == .operatorSymbol("-") || nodes[operand] == .operatorSymbol("+")) { operand += 1 }
                guard operand < nodes.count, zero([nodes[operand]]) else { return nil }
                var following = operand + 1
                while following < nodes.count && nodes[following] == .operatorSymbol("%") { following += 1 }
                if following < nodes.count && [FormulaNode.operatorSymbol("!"), .operatorSymbol("nPr"), .operatorSymbol("nCr")].contains(nodes[following]) { return nil }
                return operand
            }
            func leftLiteral(before operation: Int, wholeProduct: Bool) -> (value: Literal, position: Int)? {
                guard operation > 0 else { return nil }
                let position = operation - 1
                var prefix: [FormulaNode] = []
                var boundary = position
                if position > 0 && (nodes[position - 1] == .operatorSymbol("-") || nodes[position - 1] == .operatorSymbol("+")) {
                    let signIndex = position - 1
                    if signIndex == 0 {
                        prefix = [nodes[signIndex]]; boundary = signIndex
                    } else if case let .operatorSymbol(previous) = nodes[signIndex - 1] {
                        if previous == "+" || previous == "-" { return nil }
                        prefix = [nodes[signIndex]]; boundary = signIndex
                    }
                }
                if boundary > 0, case let .operatorSymbol(previous) = nodes[boundary - 1] {
                    if ["nCr", "nPr", "!", "%"].contains(previous) { return nil }
                    if wholeProduct && ["*", "/", "mod"].contains(previous) { return nil }
                }
                guard let value = literal(prefix + [nodes[position]]) else { return nil }
                return (value, position)
            }
            for (index, node) in nodes.enumerated() {
                guard diagnostics.count < 32 else { return }
                if node == .operatorSymbol("-"), index + 1 < nodes.count,
                   case .power = nodes[index + 1],
                   index == 0 || {
                       guard case let .operatorSymbol(previous) = nodes[index - 1] else { return false }
                       return ["+", "-", "*", "/", "mod", "nPr", "nCr", "="].contains(previous)
                   }(), warnings.count < 32 {
                    warnings.append(FormulaDiagnostic(kind: .ambiguousNegativePower, cursor: Cursor(path: path, position: index)))
                }
                func child(_ content: [FormulaNode], _ slot: Cell, required: Bool = true) {
                    walk(content, path: path + [CursorPath(atom: index, slot: slot)], required: required, depth: depth + 1)
                }
                switch node {
                case let .fraction(numerator, denominator):
                    child(numerator, .numerator)
                    let denPath = path + [CursorPath(atom: index, slot: .denominator)]
                    if zero(denominator) { add(.zeroDenominator, path: denPath, position: 0) }
                    else { child(denominator, .denominator) }
                case let .power(base, exponent):
                    if exponent.count == 1, case .power = exponent[0], warnings.count < 32 {
                        warnings.append(FormulaDiagnostic(kind: .nestedPower, cursor: Cursor(path: path + [CursorPath(atom: index, slot: .exponent)], position: 0)))
                    }
                    child(base, .base)
                    if zero(base), let value = literal(exponent), value.negative {
                        add(.zeroDenominator, path: path + [CursorPath(atom: index, slot: .exponent)], position: 0)
                    } else if literal(base)?.negative == true, hasEvenReducedDenominator(exponent) {
                        add(.invalidDomain, path: path + [CursorPath(atom: index, slot: .exponent)], position: 0)
                    }
                    child(exponent, .exponent)
                case let .radical(rootIndex, radicand):
                    let indexValue = rootIndex.flatMap { literal($0) }
                    if let rootIndex {
                        if let indexValue, indexValue.negative || indexValue.isZero || (indexValue.integerKnown && !indexValue.isInteger) {
                            add(.invalidDomain, path: path + [CursorPath(atom: index, slot: .index)], position: 0)
                        }
                        child(rootIndex, .index)
                    }
                    let even = rootIndex == nil || (indexValue.map { !$0.negative && !$0.isZero && $0.integerKnown && $0.isInteger && $0.lastDigit.isMultiple(of: 2) } ?? false)
                    if even, let value = literal(radicand), value.negative {
                        add(.invalidDomain, path: path + [CursorPath(atom: index, slot: .radicand)], position: 0)
                    }
                    child(radicand, .radicand)
                case let .log(base, argument):
                    if let base {
                        if let value = literal(base), value.negative || value.isZero || value.isOne {
                            add(.invalidDomain, path: path + [CursorPath(atom: index, slot: .base)], position: 0)
                        }
                        child(base, .base)
                    }
                    if let value = literal(argument), value.negative || value.isZero {
                        add(.invalidDomain, path: path + [CursorPath(atom: index, slot: .argument)], position: 0)
                    }
                    child(argument, .argument)
                case let .function(name, argument, _):
                    if let value = literal(argument) {
                        let invalidLog = ["ln", "log"].contains(name) && (value.negative || value.isZero)
                        let invalidInverseTrig = ["asin", "acos"].contains(name) && value.magnitudeToOne > 0
                        let invalidAcosh = name == "acosh" && (value.negative || value.magnitudeToOne < 0)
                        let invalidAtanh = name == "atanh" && value.magnitudeToOne >= 0
                        let degreeRemainder = value.integerDigits.utf8.reduce(0) { ($0 * 10 + Int($1 - 48)) % 180 }
                        let tangentPole = name == "tan" && degrees && value.integerKnown && value.isInteger && degreeRemainder == 90
                        if invalidLog || invalidInverseTrig || invalidAcosh || invalidAtanh || tangentPole {
                            add(.invalidDomain, path: path + [CursorPath(atom: index, slot: .argument)], position: 0)
                        }
                    }
                    if name == "tan", !degrees, isRadianTangentPole(argument) {
                        add(.invalidDomain, path: path + [CursorPath(atom: index, slot: .argument)], position: 0)
                    }
                    child(argument, .argument)
                case let .paren(content, _), let .abs(content, _): child(content, .content)
                case .operatorSymbol("mod"):
                    if let left = leftLiteral(before: index, wholeProduct: true), left.value.integerKnown && !left.value.isInteger {
                        add(.invalidDomain, path: path, position: left.position)
                    }
                    if let right = rightLiteral(after: index) {
                        if right.value.integerKnown && !right.value.isInteger { add(.invalidDomain, path: path, position: right.position) }
                        else if right.value.isZero { add(.zeroDivisor, path: path, position: right.position) }
                    } else if let position = zeroRightOperand(after: index) {
                        add(.zeroDivisor, path: path, position: position)
                    }
                case .operatorSymbol("nCr"), .operatorSymbol("nPr"):
                    let left = leftLiteral(before: index, wholeProduct: false)
                    let right = rightLiteral(after: index)
                    if let left, left.value.negative || (left.value.integerKnown && !left.value.isInteger) {
                        add(.invalidDomain, path: path, position: left.position)
                    } else if let right, right.value.negative || (right.value.integerKnown && !right.value.isInteger) {
                        add(.invalidDomain, path: path, position: right.position)
                    } else if let left, let right, left.value.integerKnown, left.value.isInteger,
                              right.value.integerKnown, right.value.isInteger {
                        let a = left.value.integerDigits, b = right.value.integerDigits
                        if b.count > a.count || (b.count == a.count && b > a) {
                            add(.invalidDomain, path: path, position: right.position)
                        }
                    }
                case .operatorSymbol("!"):
                    if index > 0 {
                        let operand = nodes[index - 1]
                        if let value = literal([operand]), (value.integerKnown && !value.isInteger) || (value.negative && {
                            switch operand {
                            case .paren, .fraction, .variable: return true
                            default: return false
                            }
                        }()) {
                            add(.invalidDomain, path: path, position: index - 1)
                        }
                    }
                case .operatorSymbol("/"):
                    if let position = zeroRightOperand(after: index) { add(.zeroDenominator, path: path, position: position) }
                case let .derivative(_, body): child(body, .body)
                case let .number(text) where text.isEmpty || text == ".":
                    add(.missingOperand, path: path, position: index + 1)
                case .number, .variable, .operatorSymbol, .integral, .sum: break
                }
            }
        }
        walk(snapshot.expression, path: [], required: false, depth: 0)
        return diagnostics + warnings.prefix(max(0, 32 - diagnostics.count))
    }
}
