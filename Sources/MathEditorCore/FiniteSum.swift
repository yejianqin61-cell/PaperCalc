/// A bounded exact finite sum with an integer index and rational terms.
public enum FiniteSum {
    public static func evaluate(_ snapshot: EditorSnapshot) throws -> String {
        try CalculusInputLimits.check(snapshot)
        guard snapshot.expression.count == 1,
              case let .sum(lower, upper, body) = snapshot.expression[0],
              lower.count >= 3, case let .variable(index) = lower[0],
              ["k", "n", "i", "x"].contains(index), lower[1] == .operatorSymbol("=") else {
            throw ExactCalculation.Failure.unsupported
        }
        func integer(_ nodes: [FormulaNode]) throws -> Int64 {
            let text = try ExactCalculation.evaluate(EditorSnapshot(expression: nodes, cursor: Cursor()))
            guard let value = Int64(text) else { throw ExactCalculation.Failure.undefined }
            return value
        }
        guard !body.isEmpty else { throw ExactCalculation.Failure.incomplete }
        let start = try integer(Array(lower.dropFirst(2)))
        let end = try integer(upper)
        func substitute(_ nodes: [FormulaNode], _ value: Int64) throws -> [FormulaNode] {
            try nodes.map { node in
                switch node {
                case let .variable(name) where name == index:
                    let literal: [FormulaNode] = value < 0 ? [.operatorSymbol("-"), .number(String(value.magnitude))] : [.number(String(value))]
                    return .paren(literal, close: .real)
                case let .variable(name) where name == "pi" || name == "π": return node
                case let .number(text):
                    let bytes = text.utf8
                    guard bytes.allSatisfy({ (48...57).contains($0) || $0 == 46 }),
                          bytes.filter({ $0 == 46 }).count <= 1 else {
                        throw ExactCalculation.Failure.unsupported
                    }
                    guard bytes.contains(where: { (48...57).contains($0) }) else {
                        throw ExactCalculation.Failure.incomplete
                    }
                    return node
                case let .operatorSymbol(symbol):
                    guard ["+", "-", "*", "/", "mod", "nPr", "nCr", "%", "!"].contains(symbol) else {
                        throw ExactCalculation.Failure.unsupported
                    }
                    return node
                case let .fraction(a, b): return .fraction(try substitute(a, value), try substitute(b, value))
                case let .power(a, b): return .power(try substitute(a, value), try substitute(b, value))
                case let .radical(index, radicand):
                    return .radical(index: try index.map { try substitute($0, value) }, radicand: try substitute(radicand, value))
                case let .paren(a, close): return .paren(try substitute(a, value), close: close)
                case let .abs(a, close): return .abs(try substitute(a, value), close: close)
                default: throw ExactCalculation.Failure.unsupported
                }
            }
        }
        // Check syntax without evaluating a term outside the interval.
        let sample = EditorSnapshot(expression: try substitute(body, start), cursor: Cursor())
        if let diagnostic = FormulaValidator.validate(sample).first(where: { $0.kind == .missingOperand || $0.kind == .tooComplex }) {
            throw diagnostic.kind == .tooComplex ? ExactCalculation.Failure.outOfRange : ExactCalculation.Failure.incomplete
        }
        if start > end { return "0" }
        let (distance, overflow) = end.subtractingReportingOverflow(start)
        guard !overflow, distance < 10_000 else { throw ExactCalculation.Failure.outOfRange }
        // Equal substitutions at distinct endpoints mean the index is absent from
        // this supported syntax tree, so the same exact term need only be evaluated once.
        if distance > 0, sample.expression == (try substitute(body, end)) {
            try Task<Never, Never>.checkCancellation()
            let term: String
            let isPi: Bool
            do {
                term = try ExactCalculation.evaluate(sample)
                isPi = false
            } catch ExactCalculation.Failure.unsupported {
                term = try ExactCalculation.piMultiple(for: sample).exact
                isPi = true
            }
            let expression: [FormulaNode] = [.paren(operandForResult(term), close: .real), .operatorSymbol("*"), .number(String(distance + 1))]
            let result = try ExactCalculation.value(for: EditorSnapshot(expression: expression, cursor: Cursor()))
            return isPi ? result.piMultipleExact : result.exact
        }
        var total = "0"
        var totalIsPi = false
        for value in start...end {
            try Task<Never, Never>.checkCancellation()
            let termSnapshot = EditorSnapshot(expression: try substitute(body, value), cursor: Cursor())
            let term: String
            let termIsPi: Bool
            do {
                term = try ExactCalculation.evaluate(termSnapshot)
                termIsPi = false
            } catch ExactCalculation.Failure.unsupported {
                term = try ExactCalculation.piMultiple(for: termSnapshot).exact
                termIsPi = true
            }
            if total != "0" && term != "0" && totalIsPi != termIsPi { throw ExactCalculation.Failure.unsupported }
            if total == "0" && term != "0" { totalIsPi = termIsPi }
            func operand(_ text: String) -> FormulaNode {
                let negative = text.hasPrefix("-")
                let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
                let node: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
                return .paren(negative ? [.operatorSymbol("-"), node] : [node], close: .real)
            }
            total = try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(total), .operatorSymbol("+"), operand(term)], cursor: Cursor()))
        }
        if totalIsPi {
            return try ExactCalculation.value(for: EditorSnapshot(expression: operandForResult(total), cursor: Cursor())).piMultipleExact
        }
        return total
    }

    private static func operandForResult(_ text: String) -> [FormulaNode] {
        let negative = text.hasPrefix("-")
        let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
        let node: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return negative ? [.operatorSymbol("-"), node] : [node]
    }
}
