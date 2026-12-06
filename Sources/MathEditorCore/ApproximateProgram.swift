/// Compiles a deliberately limited subset of formula IR to checked postfix instructions.
public enum ApproximateProgram {
    public enum Failure: Error { case incomplete, unsupported, tooComplex }

    public static func compile(_ snapshot: EditorSnapshot, degrees: Bool = true, integerCombinatorics: Bool = false) throws -> String {
        var parser = Parser(nodes: snapshot.expression.map(\.ir), depth: 0, degrees: degrees, integerCombinatorics: integerCombinatorics)
        let result = try parser.sum()
        guard parser.position == parser.nodes.count else { throw Failure.unsupported }
        guard result.count <= 512 else { throw Failure.tooComplex }
        let program = result.joined(separator: ",")
        guard program.utf8.count <= 8192 else { throw Failure.tooComplex }
        return program
    }

    private static func compile(_ node: MathIR, depth: Int, degrees: Bool, integerCombinatorics: Bool) throws -> [String] {
        guard depth < 64 else { throw Failure.tooComplex }
        switch node {
        case let .literal(number):
            guard !number.isEmpty, number.utf8.count <= 128,
                  number.utf8.allSatisfy({ (48...57).contains($0) || $0 == 46 }),
                  number.filter({ $0 == "." }).count <= 1,
                  number.utf8.contains(where: { (48...57).contains($0) }) else { throw Failure.unsupported }
            return ["#" + number]
        case .symbol("pi"), .symbol("π"):
            return ["p"]
        case .symbol("e"):
            return ["E"]
        case let .sequence(nodes):
            var parser = Parser(nodes: nodes, depth: depth + 1, degrees: degrees, integerCombinatorics: integerCombinatorics)
            let result = try parser.sum()
            guard parser.position == nodes.count else { throw Failure.unsupported }
            return result
        case let .fraction(numerator, denominator):
            return try compile(numerator, depth: depth + 1, degrees: degrees, integerCombinatorics: integerCombinatorics) + compile(denominator, depth: depth + 1, degrees: degrees, integerCombinatorics: integerCombinatorics) + ["/"]
        case let .call("radical", arguments) where arguments.count == 2 && arguments[0] == .literal("2"):
            return try compile(arguments[1], depth: depth + 1, degrees: degrees, integerCombinatorics: integerCombinatorics) + ["S"]
        case let .call("radical", arguments) where arguments.count == 2:
            if let exact = try? ExactCalculation.value(forIR: node) {
                let parts = exact.exact.split(separator: "/")
                let text = String(parts[0])
                var result = ["#" + (text.hasPrefix("-") ? String(text.dropFirst()) : text)]
                if text.hasPrefix("-") { result.append("N") }
                if parts.count == 2 { result += ["#" + String(parts[1]), "/"] }
                return result
            }
            return try compile(arguments[0], depth: depth + 1, degrees: degrees, integerCombinatorics: integerCombinatorics) + compile(arguments[1], depth: depth + 1, degrees: degrees, integerCombinatorics: integerCombinatorics) + ["R"]
        case let .call("power", arguments) where arguments.count == 2:
            return try compile(arguments[0], depth: depth + 1, degrees: degrees, integerCombinatorics: integerCombinatorics) + compile(arguments[1], depth: depth + 1, degrees: degrees, integerCombinatorics: integerCombinatorics) + ["P"]
        case let .call("log", arguments) where arguments.count == 1:
            return try compile(arguments[0], depth: depth + 1, degrees: degrees, integerCombinatorics: integerCombinatorics) + ["D"]
        case let .call("log", arguments) where arguments.count == 2 && arguments[0] == .hole:
            return try compile(arguments[1], depth: depth + 1, degrees: degrees, integerCombinatorics: integerCombinatorics) + ["L"]
        case let .call("log", arguments) where arguments.count == 2:
            return try compile(arguments[0], depth: depth + 1, degrees: degrees, integerCombinatorics: integerCombinatorics) + compile(arguments[1], depth: depth + 1, degrees: degrees, integerCombinatorics: integerCombinatorics) + ["B"]
        case let .call(name, arguments) where arguments.count == 1 && ["sin", "cos", "tan"].contains(name):
            let operation: String
            switch name {
            case "sin": operation = degrees ? "u" : "s"
            case "cos": operation = degrees ? "v" : "c"
            default: operation = degrees ? "w" : "t"
            }
            return try compile(arguments[0], depth: depth + 1, degrees: degrees, integerCombinatorics: integerCombinatorics) + [operation]
        case let .call(name, arguments) where arguments.count == 1 && ["asin", "acos", "atan"].contains(name):
            // Integer programs use K for nCr; approximate programs use it for
            // degree-mode atan. Never let an inverse function cross that boundary.
            guard !integerCombinatorics else { throw Failure.unsupported }
            let operation: String
            switch name {
            case "asin": operation = degrees ? "I" : "i"
            case "acos": operation = degrees ? "J" : "j"
            default: operation = degrees ? "K" : "k"
            }
            return try compile(arguments[0], depth: depth + 1, degrees: degrees, integerCombinatorics: integerCombinatorics) + [operation]
        case let .call(name, arguments) where arguments.count == 1 && ["sinh", "cosh", "tanh", "asinh", "acosh", "atanh"].contains(name):
            let operation: String
            switch name {
            case "sinh": operation = "H"
            case "cosh": operation = "C"
            case "tanh": operation = "T"
            case "asinh": operation = "h"
            case "acosh": operation = "f"
            default: operation = "g"
            }
            return try compile(arguments[0], depth: depth + 1, degrees: degrees, integerCombinatorics: integerCombinatorics) + [operation]
        case let .call("approx", arguments) where arguments.count == 1:
            return try compile(arguments[0], depth: depth + 1, degrees: degrees, integerCombinatorics: integerCombinatorics) + ["~"]
        case let .call("abs", arguments) where arguments.count == 1:
            return try compile(arguments[0], depth: depth + 1, degrees: degrees, integerCombinatorics: integerCombinatorics) + ["A"]
        case .hole: throw Failure.incomplete
        default: throw Failure.unsupported
        }
    }

    private struct Parser {
        let nodes: [MathIR]
        let depth: Int
        let degrees: Bool
        let integerCombinatorics: Bool
        var position = 0
        var next: MathIR? { nodes.indices.contains(position) ? nodes[position] : nil }

        mutating func sum() throws -> [String] {
            var result = try product()
            while next == .symbol("+") || next == .symbol("-") {
                let operation = next == .symbol("+") ? "+" : "-"
                position += 1
                result += try product()
                result.append(operation)
            }
            return result
        }

        mutating func product() throws -> [String] {
            var result = try combinatorial()
            while let node = next {
                switch node {
                case .symbol("*"), .symbol("/"), .symbol("mod"):
                    if node == .symbol("mod") && !integerCombinatorics { return result }
                    position += 1
                    result += try combinatorial()
                    if node == .symbol("mod") { result.append("M") }
                    else { result.append(node == .symbol("*") ? "*" : "/") }
                case .literal, .sequence, .fraction, .call, .hole, .symbol("pi"), .symbol("π"), .symbol("e"):
                    result += try combinatorial()
                    result.append("*")
                default: return result
                }
            }
            return result
        }

        mutating func combinatorial() throws -> [String] {
            var result = try operand()
            while integerCombinatorics && (next == .symbol("nCr") || next == .symbol("nPr")) {
                let operation = next == .symbol("nCr") ? "K" : "Q"
                position += 1
                result += try operand()
                result.append(operation)
            }
            return result
        }

        mutating func operand() throws -> [String] {
            var negative = false
            while next == .symbol("+") || next == .symbol("-") {
                if next == .symbol("-") { negative.toggle() }
                position += 1
            }
            guard let node = next else { throw Failure.incomplete }
            position += 1
            var result = try ApproximateProgram.compile(node, depth: depth + 1, degrees: degrees, integerCombinatorics: integerCombinatorics)
            while next == .symbol("%") || next == .symbol("!") {
                if next == .symbol("%") { result += ["#100", "/"] }
                else { result.append("F") }
                position += 1
            }
            if negative { result.append("N") }
            return result
        }
    }
}
