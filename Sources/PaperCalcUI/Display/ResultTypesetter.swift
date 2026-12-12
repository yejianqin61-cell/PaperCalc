import Foundation

public enum ResultTypesetter {
    public static let maximumLength = 200

    public static func latex(for result: String) -> String? {
        guard result.count <= maximumLength else { return nil }
        let text = result.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let tokens = ResultToken.scan(text) else { return nil }
        var parser = ResultParser(tokens: tokens)
        return parser.statement()
    }
}

private enum ResultToken: Equatable {
    case number(String, exponent: String?)
    case word(String)
    case symbol(Character)

    static func scan(_ text: String) -> [ResultToken]? {
        let characters = Array(text)
        var tokens: [ResultToken] = []
        var index = 0

        func isDigit(_ offset: Int) -> Bool {
            offset < characters.count && characters[offset].isASCII && characters[offset].isNumber
        }

        func isLetter(_ offset: Int) -> Bool {
            offset < characters.count && characters[offset].isASCII && characters[offset].isLetter
        }

        func digits() -> String {
            var run = ""
            while isDigit(index) {
                run.append(characters[index])
                index += 1
            }
            return run
        }

        while index < characters.count {
            let character = characters[index]
            if isDigit(index) {
                var value = digits()
                if index < characters.count, characters[index] == ".", isDigit(index + 1) {
                    index += 1
                    value += "." + digits()
                }
                var exponent: String?
                if isDigit(index + 2), characters[index] == "e", characters[index + 1] == "+" || characters[index + 1] == "-" {
                    let sign = characters[index + 1] == "-" ? "-" : ""
                    index += 2
                    exponent = sign + digits()
                }
                tokens.append(.number(value, exponent: exponent))
                continue
            }
            if isLetter(index) {
                var word = ""
                while isLetter(index) {
                    word.append(characters[index])
                    index += 1
                }
                tokens.append(.word(word))
                continue
            }
            switch character {
            case " ": break
            case "π": tokens.append(.word("pi"))
            case "θ": tokens.append(.word("theta"))
            case "*" where index + 1 < characters.count && characters[index + 1] == "*":
                tokens.append(.symbol("^"))
                index += 1
            case "*", "×", "·": tokens.append(.symbol("*"))
            case "/", "÷": tokens.append(.symbol("/"))
            case "-", "−": tokens.append(.symbol("-"))
            case "+", "^", "(", ")", "|", ",", "√", "∞", "=", "≈": tokens.append(.symbol(character))
            default: return nil
            }
            index += 1
        }
        return tokens
    }
}

private indirect enum ResultNode {
    case atom(String)
    case scientific(String, exponent: String)
    case negated(ResultNode)
    case sum(ResultNode, [(minus: Bool, term: ResultNode)])
    case product([ResultNode])
    case fraction(ResultNode, ResultNode)
    case power(ResultNode, ResultNode)
    case root(ResultNode?, ResultNode)
    case call(String, ResultNode)
    case group(ResultNode)
    case absolute(ResultNode)

    var latex: String {
        switch self {
        case let .atom(value):
            return value
        case let .scientific(mantissa, exponent):
            return "\(mantissa)\\times 10^{\(exponent)}"
        case let .negated(value):
            return "-" + value.latex
        case let .sum(first, rest):
            return rest.reduce(first.latex) { $0 + ($1.minus ? "-" : "+") + $1.term.latex }
        case let .product(factors):
            return Self.juxtaposed(factors)
        case let .fraction(top, bottom):
            return "\\frac{\(top.ungrouped.latex)}{\(bottom.ungrouped.latex)}"
        case let .power(base, exponent):
            return "\(base.asBase)^{\(exponent.ungrouped.latex)}"
        case let .root(index, radicand):
            let degree = index.map { "[\($0.latex)]" } ?? ""
            return "\\sqrt\(degree){\(radicand.ungrouped.latex)}"
        case let .call(name, argument):
            return "\(name)\\left(\(argument.latex)\\right)"
        case let .group(inner):
            if case .fraction = inner { return inner.latex }
            return "\\left(\(inner.latex)\\right)"
        case let .absolute(inner):
            return "\\left|\(inner.latex)\\right|"
        }
    }

    var ungrouped: ResultNode {
        if case let .group(inner) = self { return inner }
        return self
    }

    var asBase: String {
        switch self {
        case .atom, .call, .root, .absolute: return latex
        default: return "\\left(\(ungrouped.latex)\\right)"
        }
    }

    private static func juxtaposed(_ factors: [ResultNode]) -> String {
        var output = ""
        for factor in factors {
            var next = factor.latex
            if output.isEmpty {
                output = next
                continue
            }
            if next.hasPrefix("-") { next = "\\left(\(next)\\right)" }
            let readsAsMixedNumber = next.hasPrefix("\\frac") && output.last?.isNumber == true
            if next.first?.isNumber == true || readsAsMixedNumber {
                output += "\\times " + next
            } else if next.first?.isLetter == true, endsWithCommand(output) {
                output += " " + next
            } else {
                output += next
            }
        }
        return output
    }

    private static func endsWithCommand(_ text: String) -> Bool {
        guard let slash = text.lastIndex(of: "\\") else { return false }
        let name = text[text.index(after: slash)...]
        return !name.isEmpty && name.allSatisfy(\.isLetter)
    }
}

private struct ResultParser {
    private static let functions = [
        "sin": "\\sin", "cos": "\\cos", "tan": "\\tan",
        "asin": "\\arcsin", "acos": "\\arccos", "atan": "\\arctan",
        "sinh": "\\sinh", "cosh": "\\cosh", "tanh": "\\tanh",
        "asinh": "\\operatorname{arsinh}", "acosh": "\\operatorname{arcosh}", "atanh": "\\operatorname{artanh}",
        "log": "\\ln", "ln": "\\ln"
    ]

    let tokens: [ResultToken]
    var position = 0

    var next: ResultToken? {
        position < tokens.count ? tokens[position] : nil
    }

    mutating func statement() -> String? {
        var prefix = ""
        if take("≈") {
            prefix = "\\approx "
        } else if tokens.count > 2, case let .word(name) = tokens[0], name.count == 1,
                  tokens[1] == .symbol("=") || tokens[1] == .symbol("≈") {
            prefix = name + (tokens[1] == .symbol("=") ? "=" : "\\approx ")
            position = 2
        }
        var values: [String] = []
        repeat {
            guard let value = sum() else { return nil }
            values.append(value.latex)
        } while take(",")
        guard next == nil else { return nil }
        return prefix + values.joined(separator: ",\\;")
    }

    private mutating func take(_ symbol: Character) -> Bool {
        guard next == .symbol(symbol) else { return false }
        position += 1
        return true
    }

    private mutating func sum() -> ResultNode? {
        let negative = take("-")
        guard var first = term() else { return nil }
        if negative { first = .negated(first) }
        var rest: [(minus: Bool, term: ResultNode)] = []
        while true {
            let minus: Bool
            if take("+") {
                minus = false
            } else if take("-") {
                minus = true
            } else {
                break
            }
            guard let value = term() else { return nil }
            rest.append((minus: minus, term: value))
        }
        return rest.isEmpty ? first : .sum(first, rest)
    }

    private mutating func term() -> ResultNode? {
        guard let first = factor() else { return nil }
        var factors = [first]
        while true {
            if take("/") {
                guard let divisor = factor() else { return nil }
                factors = [.fraction(product(factors), divisor)]
            } else if take("*") || startsOperand {
                guard let value = factor() else { return nil }
                factors.append(value)
            } else {
                return product(factors)
            }
        }
    }

    private func product(_ factors: [ResultNode]) -> ResultNode {
        factors.count == 1 ? factors[0] : .product(factors)
    }

    private var startsOperand: Bool {
        switch next {
        case .number, .word: return true
        case let .symbol(symbol): return symbol == "(" || symbol == "√" || symbol == "∞"
        case nil: return false
        }
    }

    private mutating func factor() -> ResultNode? {
        if take("-") { return factor().map { .negated($0) } }
        guard let base = primary() else { return nil }
        guard take("^") else { return base }
        return factor().map { .power(base, $0) }
    }

    private mutating func primary() -> ResultNode? {
        guard let token = next else { return nil }
        position += 1
        switch token {
        case let .number(value, exponent):
            if let exponent { return .scientific(value, exponent: exponent) }
            guard value.allSatisfy(\.isNumber), position + 1 < tokens.count,
                  tokens[position] == .symbol("√"), tokens[position + 1] == .symbol("(") else {
                return .atom(value)
            }
            position += 1
            return primary().map { .root(.atom(value), $0) }
        case let .word(name):
            return named(name)
        case .symbol("("):
            guard let inner = sum(), take(")") else { return nil }
            return .group(inner)
        case .symbol("|"):
            guard let inner = sum(), take("|") else { return nil }
            return .absolute(inner)
        case .symbol("√"):
            return primary().map { .root(nil, $0) }
        case .symbol("∞"):
            return .atom("\\infty")
        case .symbol:
            return nil
        }
    }

    private mutating func named(_ name: String) -> ResultNode? {
        switch name {
        case "pi": return .atom("\\pi")
        case "theta": return .atom("\\theta")
        case "E": return .atom("e")
        default: break
        }
        if name.count == 1 { return .atom(name) }
        guard take("("), let argument = sum(), take(")") else { return nil }
        switch name {
        case "sqrt": return .root(nil, argument)
        case "cbrt": return .root(.atom("3"), argument)
        case "abs": return .absolute(argument)
        case "exp": return .power(.atom("e"), argument)
        default: return Self.functions[name].map { .call($0, argument) }
        }
    }
}
