/// Bounds work before recursive calculus compilation or repeated substitution.
enum CalculusInputLimits {
    static func check(_ snapshot: EditorSnapshot) throws {
        guard snapshot.expression.count <= 512 else { throw ExactCalculation.Failure.outOfRange }
        var pending: [(FormulaNode, Int)] = snapshot.expression.map { ($0, 0) }
        var visited = 0
        while let (node, depth) = pending.popLast() {
            try Task<Never, Never>.checkCancellation()
            visited += 1
            guard visited <= 512, depth < 32 else { throw ExactCalculation.Failure.outOfRange }
            func append(_ nodes: [FormulaNode]) throws {
                guard nodes.count <= 512 - visited - pending.count else { throw ExactCalculation.Failure.outOfRange }
                pending.append(contentsOf: nodes.map { ($0, depth + 1) })
            }
            switch node {
            case let .number(text), let .variable(text), let .operatorSymbol(text):
                guard text.utf8.count <= 128 else { throw ExactCalculation.Failure.outOfRange }
            case let .fraction(a, b), let .power(a, b): try append(a); try append(b)
            case let .radical(index, radicand): if let index { try append(index) }; try append(radicand)
            case let .log(base, argument): if let base { try append(base) }; try append(argument)
            case let .integral(lower, upper, body, variable):
                guard variable.utf8.count <= 128 else { throw ExactCalculation.Failure.outOfRange }
                try append(lower); try append(upper); try append(body)
            case let .sum(lower, upper, body): try append(lower); try append(upper); try append(body)
            case let .derivative(variable, body):
                guard variable.utf8.count <= 128 else { throw ExactCalculation.Failure.outOfRange }
                try append(body)
            case let .function(name, argument, _):
                guard name.utf8.count <= 128 else { throw ExactCalculation.Failure.outOfRange }
                try append(argument)
            case let .paren(content, _), let .abs(content, _): try append(content)
            }
        }
    }
}
