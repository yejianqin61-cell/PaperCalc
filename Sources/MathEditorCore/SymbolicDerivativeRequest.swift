/// A conservative request for the first derivative of a supported single-variable expression.
public struct SymbolicDerivativeRequest: Equatable, Sendable {
    public enum Failure: Error, Equatable { case incomplete, unsupported, tooComplex }
    public let expression: String
    public let variable: String

    public static func compile(_ snapshot: EditorSnapshot, degrees: Bool = true) throws -> Self {
        guard snapshot.expression.count == 1,
              case let .derivative(variable, body) = snapshot.expression[0], variable == "x" else { throw Failure.unsupported }
        var budget = 512
        let term = try sequence(body, depth: 0, budget: &budget, degrees: degrees)
        guard term.text.utf8.count <= 8192 else { throw Failure.tooComplex }
        return Self(expression: term.text, variable: variable)
    }

    private enum Sign {
        case positive, negative, nonnegative, unknown

        static func adding(_ left: Sign, _ right: Sign) -> Sign {
            if left == .unknown || right == .unknown || left == .negative || right == .negative { return .unknown }
            return left == .positive || right == .positive ? .positive : .nonnegative
        }

        static func multiplying(_ left: Sign, _ right: Sign) -> Sign {
            if left == .unknown || right == .unknown || left == .negative || right == .negative { return .unknown }
            return left == .positive && right == .positive ? .positive : .nonnegative
        }
    }

    private struct Term {
        let text: String
        /// True only when this is a provably nonzero supported constant.
        let nonzeroConstant: Bool
        let sign: Sign

        init(text: String, nonzeroConstant: Bool, sign: Sign = .unknown) {
            self.text = text
            self.nonzeroConstant = nonzeroConstant
            self.sign = sign
        }
    }

    /// Prove a denominator is a nonzero constant only after polynomial parsing
    /// has validated all of its original subexpressions and domains.
    private static func refineConstantDenominator(_ term: Term, nodes: [FormulaNode]) throws -> Term {
        guard !term.nonzeroConstant, term.sign != .positive, term.sign != .negative else { return term }
        do {
            let coefficients = try PolynomialIntegral.normalizedCoefficients(for: EditorSnapshot(expression: nodes, cursor: Cursor()))
            guard coefficients.count == 1, coefficients[0] != "0" else { return term }
            return Term(text: term.text, nonzeroConstant: true, sign: coefficients[0].hasPrefix("-") ? .negative : .positive)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            return term
        }
    }

    private static func sequence(_ nodes: [FormulaNode], depth: Int, budget: inout Int, degrees: Bool) throws -> Term {
        guard depth < 32 else { throw Failure.tooComplex }
        guard !nodes.isEmpty else { throw Failure.incomplete }
        guard nodes.count <= budget else { throw Failure.tooComplex }
        budget -= nodes.count
        var parser = Parser(nodes: nodes, depth: depth, budget: budget, degrees: degrees)
        let result = try parser.sum()
        guard parser.position == nodes.count else { throw Failure.unsupported }
        budget = parser.budget
        guard result.text.utf8.count <= 8192 else { throw Failure.tooComplex }
        return result
    }

    private static func atom(_ node: FormulaNode, depth: Int, budget: inout Int, degrees: Bool) throws -> Term {
        guard depth < 32 else { throw Failure.tooComplex }
        switch node {
        case let .number(text):
            guard !text.isEmpty, text.utf8.count <= 128,
                  text.utf8.allSatisfy({ (48...57).contains($0) || $0 == 46 }),
                  text.utf8.contains(where: { (48...57).contains($0) }) else { throw Failure.unsupported }
            let parts = text.split(separator: ".", omittingEmptySubsequences: false)
            guard parts.count <= 2 else { throw Failure.unsupported }
            let fractional = parts.count == 2 ? String(parts[1]) : ""
            let digits = (String(parts[0]) + fractional).drop(while: { $0 == "0" })
            let numerator = digits.isEmpty ? "0" : String(digits)
            let text = fractional.isEmpty ? numerator : "(\(numerator)/1\(String(repeating: "0", count: fractional.count)))"
            return Term(text: text, nonzeroConstant: numerator != "0", sign: numerator == "0" ? .nonnegative : .positive)
        case let .variable(name) where name == "x": return Term(text: "x", nonzeroConstant: false)
        case let .variable(name) where name == "e": return Term(text: "E", nonzeroConstant: true, sign: .positive)
        case let .variable(name) where name == "pi" || name == "π": return Term(text: "pi", nonzeroConstant: true, sign: .positive)
        case let .paren(content, _):
            let value = try sequence(content, depth: depth + 1, budget: &budget, degrees: degrees)
            return Term(text: "(\(value.text))", nonzeroConstant: value.nonzeroConstant, sign: value.sign)
        case let .fraction(top, bottom):
            let numerator = try sequence(top, depth: depth + 1, budget: &budget, degrees: degrees)
            let denominator = try refineConstantDenominator(sequence(bottom, depth: depth + 1, budget: &budget, degrees: degrees), nodes: bottom)
            guard denominator.nonzeroConstant || denominator.sign == .positive || denominator.sign == .negative else { throw Failure.unsupported }
            return Term(text: "(\(numerator.text)/\(denominator.text))", nonzeroConstant: false,
                        sign: denominator.sign == .positive ? numerator.sign : .unknown)
        case let .power(base, exponent):
            if exponent.count == 1, case let .number(text) = exponent[0],
               !text.isEmpty, text.utf8.count <= 128, text.utf8.allSatisfy({ (48...57).contains($0) }),
               let value = Int(text), (0...16).contains(value) {
                guard budget > 0 else { throw Failure.tooComplex }
                budget -= 1
                let base = try sequence(base, depth: depth + 1, budget: &budget, degrees: degrees)
                let sign: Sign = value == 0 || base.sign == .positive ? .positive :
                    (value.isMultiple(of: 2) || base.sign == .nonnegative ? .nonnegative : .unknown)
                return Term(text: "(\(base.text)^\(value))", nonzeroConstant: false, sign: sign)
            }
            let base = try sequence(base, depth: depth + 1, budget: &budget, degrees: degrees)
            guard base.sign == .positive else { throw Failure.unsupported }
            let exponent = try sequence(exponent, depth: depth + 1, budget: &budget, degrees: degrees)
            return Term(text: "(\(base.text)^\(exponent.text))", nonzeroConstant: false, sign: .positive)
        case let .radical(index, radicand):
            let rootIndex: Int
            if let index {
                guard index.count == 1, case let .number(text) = index[0],
                      !text.isEmpty, text.utf8.count <= 128, text.utf8.allSatisfy({ (48...57).contains($0) }),
                      let parsed = Int(text), (1...16).contains(parsed) else { throw Failure.unsupported }
                guard budget > 0 else { throw Failure.tooComplex }
                budget -= 1
                rootIndex = parsed
            } else { rootIndex = 2 }
            let value = try sequence(radicand, depth: depth + 1, budget: &budget, degrees: degrees)
            guard value.sign == .positive else { throw Failure.unsupported }
            return Term(text: "(\(value.text)^(1/\(rootIndex)))", nonzeroConstant: false, sign: .positive)
        case let .log(base, argument):
            let value = try sequence(argument, depth: depth + 1, budget: &budget, degrees: degrees)
            guard value.sign == .positive else { throw Failure.unsupported }
            guard let base else { return Term(text: "log(\(value.text))", nonzeroConstant: false) }
            let baseValue = try sequence(base, depth: depth + 1, budget: &budget, degrees: degrees)
            guard base.count == 1, baseValue.sign == .positive else { throw Failure.unsupported }
            switch base[0] {
            case let .number(text):
                let parts = text.split(separator: ".", omittingEmptySubsequences: false)
                let integer = parts[0].drop(while: { $0 == "0" })
                let fractionalIsZero = parts.count == 1 || parts[1].allSatisfy({ $0 == "0" })
                guard !(integer == "1" && fractionalIsZero) else { throw Failure.unsupported }
            case .variable("e"), .variable("pi"), .variable("π"): break
            default: throw Failure.unsupported
            }
            return Term(text: "(log(\(value.text))/log(\(baseValue.text)))", nonzeroConstant: false)
        case let .function(name, argument, _) where name == "ln" || name == "log":
            let value = try sequence(argument, depth: depth + 1, budget: &budget, degrees: degrees)
            guard value.sign == .positive else { throw Failure.unsupported }
            let natural = "log(\(value.text))"
            return Term(text: name == "log" ? "(\(natural)/log(10))" : natural, nonzeroConstant: false)
        case let .function(name, argument, _) where name == "sin" || name == "cos":
            let value = try sequence(argument, depth: depth + 1, budget: &budget, degrees: degrees)
            let radians = degrees ? "((\(value.text)*pi)/180)" : value.text
            return Term(text: "\(name)(\(radians))", nonzeroConstant: false)
        case let .function(name, argument, _) where ["sinh", "cosh", "tanh", "asinh", "atan"].contains(name):
            let value = try sequence(argument, depth: depth + 1, budget: &budget, degrees: degrees)
            let function = "\(name)(\(value.text))"
            return Term(text: name == "atan" && degrees ? "((\(function)*180)/pi)" : function,
                        nonzeroConstant: false, sign: name == "cosh" ? .positive : .unknown)
        default: throw Failure.unsupported
        }
    }

    private struct Parser {
        let nodes: [FormulaNode]
        let depth: Int
        var budget: Int
        let degrees: Bool
        var position = 0
        var next: FormulaNode? { nodes.indices.contains(position) ? nodes[position] : nil }

        mutating func sum() throws -> Term {
            var result = try product()
            while next == .operatorSymbol("+") || next == .operatorSymbol("-") {
                let operation = next == .operatorSymbol("+") ? "+" : "-"
                position += 1
                let right = try product()
                result = Term(text: "(\(result.text)\(operation)\(right.text))", nonzeroConstant: false,
                              sign: operation == "+" ? Sign.adding(result.sign, right.sign) : .unknown)
                guard result.text.utf8.count <= 8192 else { throw Failure.tooComplex }
            }
            return result
        }

        mutating func product() throws -> Term {
            var result = try operand()
            while let node = next {
                if node == .operatorSymbol("*") || node == .operatorSymbol("/") {
                    let divide = node == .operatorSymbol("/")
                    position += 1
                    let start = position
                    var right = try operand()
                    if divide { right = try SymbolicDerivativeRequest.refineConstantDenominator(right, nodes: Array(nodes[start..<position])) }
                    if divide && !right.nonzeroConstant && right.sign != .positive && right.sign != .negative { throw Failure.unsupported }
                    result = Term(text: "(\(result.text)\(divide ? "/" : "*")\(right.text))", nonzeroConstant: false,
                                  sign: divide ? (right.sign == .positive ? result.sign : .unknown) : Sign.multiplying(result.sign, right.sign))
                } else {
                    switch node {
                    case .number, .variable, .paren, .fraction, .power, .radical, .function, .log:
                        let right = try operand()
                        result = Term(text: "(\(result.text)*\(right.text))", nonzeroConstant: false,
                                      sign: Sign.multiplying(result.sign, right.sign))
                    default: return result
                    }
                }
                guard result.text.utf8.count <= 8192 else { throw Failure.tooComplex }
            }
            return result
        }

        mutating func operand() throws -> Term {
            var negative = false
            while next == .operatorSymbol("+") || next == .operatorSymbol("-") {
                if next == .operatorSymbol("-") { negative.toggle() }
                position += 1
            }
            guard let node = next else { throw Failure.incomplete }
            position += 1
            let value = try SymbolicDerivativeRequest.atom(node, depth: depth + 1, budget: &budget, degrees: degrees)
            guard negative else { return value }
            let sign: Sign = value.sign == .positive ? .negative : (value.sign == .negative ? .positive : .unknown)
            return Term(text: "(-\(value.text))", nonzeroConstant: value.nonzeroConstant, sign: sign)
        }
    }
}
