import Foundation

/// Approximate finite integrals of constants and bounded linear sin/cos arguments.
public enum NumericTrigonometricIntegral {
    private static func integrand(_ snapshot: EditorSnapshot) -> (String, Double, Double)? {
        guard snapshot.expression.count == 1,
              case let .integral(_, _, body, variable) = snapshot.expression[0], variable == "x",
              body.count == 1, case let .function(name, argument, _) = body[0],
              (name == "sin" || name == "cos") else { return nil }
        var nodes = argument[...]
        var sign = 1
        if nodes.first == .operatorSymbol("-") { sign = -1; nodes = nodes.dropFirst() }
        // A fraction cell can hold the same bounded linear term as x / n.
        if let first = nodes.first, case let .fraction(top, bottom) = first, bottom.count == 1 {
            let isVariable = top == [.variable("x")]
            let startsWithNumber: Bool
            if let node = top.first, case .number = node { startsWithNumber = true } else { startsWithNumber = false }
            let isScaledVariable = startsWithNumber && top.count == 2 && top[1] == .variable("x")
            let isExplicitProduct = startsWithNumber && top.count == 3 && top[1] == .operatorSymbol("*") && top[2] == .variable("x")
            if isVariable || isScaledVariable || isExplicitProduct {
                nodes = (top + [.operatorSymbol("/"), bottom[0]] + nodes.dropFirst())[...]
            }
        }
        func phaseMagnitude(_ node: FormulaNode) -> Double? {
            func validNumber(_ node: FormulaNode) -> Bool {
                guard case let .number(text) = node, !text.isEmpty, text.utf8.count <= 128 else { return false }
                return text.utf8.allSatisfy { (48...57).contains($0) || $0 == 46 }
            }
            switch node {
            case .number: guard validNumber(node) else { return nil }
            case let .fraction(top, bottom):
                guard top.count == 1, bottom.count == 1, validNumber(top[0]), validNumber(bottom[0]) else { return nil }
            default: return nil
            }
            guard let exact = try? ExactCalculation.evaluate(EditorSnapshot(expression: [node], cursor: Cursor())) else { return nil }
            let parts = exact.split(separator: "/")
            guard let numerator = Double(parts[0]),
                  let denominator = parts.count == 2 ? Double(parts[1]) : 1.0 else { return nil }
            let value = numerator / denominator
            guard value.isFinite, value >= 0, value <= 10_000 else { return nil }
            return value
        }
        func phaseMagnitude(_ nodes: ArraySlice<FormulaNode>) -> Double? {
            if nodes.count == 1, let node = nodes.first { return phaseMagnitude(node) }
            let values = Array(nodes)
            guard values.count == 3, values[1] == .operatorSymbol("/") else { return nil }
            return phaseMagnitude(.fraction([values[0]], [values[2]]))
        }
        if let magnitude = phaseMagnitude(nodes) {
            return (name, 0, Double(sign) * magnitude)
        }
        var coefficient = 1
        if let first = nodes.first, case let .number(text) = first {
            guard !text.isEmpty, text.utf8.count <= 2, text.utf8.allSatisfy({ (48...57).contains($0) }),
                  let parsed = Int(text), (0...16).contains(parsed) else { return nil }
            coefficient = parsed
            nodes = nodes.dropFirst()
            if nodes.first == .operatorSymbol("*") { nodes = nodes.dropFirst() }
        }
        guard nodes.first == .variable("x") else { return nil }
        nodes = nodes.dropFirst()
        var divisor = 1
        if nodes.first == .operatorSymbol("/") {
            nodes = nodes.dropFirst()
            guard let node = nodes.first, case let .number(text) = node,
                  !text.isEmpty, text.utf8.count <= 2, text.utf8.allSatisfy({ (48...57).contains($0) }),
                  let parsed = Int(text), (1...16).contains(parsed) else { return nil }
            divisor = parsed
            nodes = nodes.dropFirst()
        }
        let slope = Double(sign * coefficient) / Double(divisor)
        if nodes.isEmpty { return (name, slope, 0) }
        guard nodes.first == .operatorSymbol("+") || nodes.first == .operatorSymbol("-"),
              let magnitude = phaseMagnitude(nodes.dropFirst()) else { return nil }
        return (name, slope, nodes.first == .operatorSymbol("-") ? -magnitude : magnitude)
    }

    public static func supports(_ snapshot: EditorSnapshot) -> Bool { integrand(snapshot) != nil }

    public static func evaluate(_ snapshot: EditorSnapshot, degrees: Bool) throws -> String {
        try CalculusInputLimits.check(snapshot)
        guard let (name, coefficient, phase) = integrand(snapshot),
              case let .integral(lower, upper, _, _) = snapshot.expression[0] else { throw ExactCalculation.Failure.unsupported }
        func asDouble(_ exact: String) throws -> Double {
            let parts = exact.split(separator: "/")
            guard let numerator = Double(parts[0]), let denominator = Double(parts.count == 2 ? String(parts[1]) : "1") else {
                throw ExactCalculation.Failure.outOfRange
            }
            let value = numerator / denominator
            guard value.isFinite else { throw ExactCalculation.Failure.outOfRange }
            return value
        }
        let exactA = try ExactCalculation.evaluate(EditorSnapshot(expression: lower, cursor: Cursor()))
        let exactB = try ExactCalculation.evaluate(EditorSnapshot(expression: upper, cursor: Cursor()))
        let a = try asDouble(exactA), b = try asDouble(exactB)
        guard abs(a) <= 10_000, abs(b) <= 10_000 else { throw ExactCalculation.Failure.outOfRange }
        let widthNodes: [FormulaNode] = [.paren(upper, close: .real), .operatorSymbol("-"), .paren(lower, close: .real)]
        let exactWidth = try ExactCalculation.evaluate(EditorSnapshot(expression: widthNodes, cursor: Cursor()))
        let width = try asDouble(exactWidth)
        guard abs(width) <= 1_000 else { throw ExactCalculation.Failure.outOfRange }
        if width == 0 { return "0" }
        guard a != b else { throw ExactCalculation.Failure.outOfRange }
        guard abs(width) >= max(a.ulp, b.ulp) * 128 else { throw ExactCalculation.Failure.outOfRange }
        let unit = degrees ? Double.pi / 180 : 1.0
        let factor = unit * coefficient
        let offset = unit * phase
        let startPhase = offset.addingProduct(a, factor)
        let phaseWidth = width * factor
        var count = max(2, Int(ceil(abs(width * factor) / (Double.pi / 8))))
        if count % 2 != 0 { count += 1 }
        func simpson(_ n: Int) throws -> Double {
            let step = width / Double(n)
            let phaseStep = phaseWidth / Double(n)
            func f(_ angle: Double) -> Double { name == "sin" ? sin(angle) : cos(angle) }
            var total = f(startPhase) + f(startPhase + phaseWidth), correction = 0.0
            for i in 1..<n {
                if i % 64 == 0 { try Task<Never, Never>.checkCancellation() }
                let angle = startPhase.addingProduct(Double(i), phaseStep)
                let term = (i % 2 == 0 ? 2.0 : 4.0) * f(angle)
                let adjusted = term - correction
                let next = total + adjusted
                correction = (next - total) - adjusted
                total = next
            }
            return total * step / 3
        }
        var previous = try simpson(count)
        while count <= 524_288 {
            try Task<Never, Never>.checkCancellation()
            count *= 2
            let current = try simpson(count)
            let errorEstimate = abs(current - previous) / 15
            if current.isFinite, errorEstimate <= 1e-11 * max(1, abs(current)) {
                let corrected = current + (current - previous) / 15
                return String(format: "%.15g", locale: Locale(identifier: "en_US_POSIX"), corrected == 0 ? 0 : corrected)
            }
            previous = current
        }
        throw ExactCalculation.Failure.outOfRange
    }
}
