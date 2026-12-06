import Foundation

/// A deliberately limited continuous equation: sin(x) or cos(x) equals a rational constant.
public struct NumericTrigonometricEquation: Sendable {
    public enum Function: String, Sendable { case sine = "sin", cosine = "cos" }
    public let function: Function
    public let constant: String
    public let degrees: Bool
    private let target: Double

    public static func compile(_ snapshot: EditorSnapshot, degrees: Bool) throws -> Self {
        let equals = snapshot.expression.indices.filter { snapshot.expression[$0] == .operatorSymbol("=") }
        guard equals.count == 1, let index = equals.first else { throw ExactCalculation.Failure.unsupported }
        let left = Array(snapshot.expression[..<index]), right = Array(snapshot.expression.dropFirst(index + 1))
        func trigonometricFunction(_ nodes: [FormulaNode]) -> Function? {
            guard nodes.count == 1, case let .function(name, argument, close) = nodes[0],
                  close == .real, argument == [.variable("x")] else { return nil }
            return Function(rawValue: name)
        }
        func closed(_ nodes: [FormulaNode], depth: Int = 0) -> Bool {
            guard depth < 32 else { return false }
            return nodes.allSatisfy { node in
                switch node {
                case let .number(value): return !value.isEmpty
                case .operatorSymbol: return true
                case let .paren(body, close): return close == .real && closed(body, depth: depth + 1)
                case let .fraction(a, b), let .power(a, b): return closed(a, depth: depth + 1) && closed(b, depth: depth + 1)
                default: return false
                }
            }
        }
        let constantNodes: [FormulaNode]
        let function: Function
        if let found = trigonometricFunction(left) { function = found; constantNodes = right }
        else if let found = trigonometricFunction(right) { function = found; constantNodes = left }
        else { throw ExactCalculation.Failure.unsupported }
        guard closed(constantNodes) else { throw ExactCalculation.Failure.unsupported }
        let constant = try ExactCalculation.evaluate(EditorSnapshot(expression: constantNodes, cursor: Cursor()))
        let parts = constant.split(separator: "/")
        guard let numerator = Double(parts[0]), let denominator = parts.count == 2 ? Double(parts[1]) : 1 else { throw ExactCalculation.Failure.outOfRange }
        let target = numerator / denominator
        guard target.isFinite else { throw ExactCalculation.Failure.outOfRange }
        return Self(function: function, constant: constant, degrees: degrees, target: target)
    }

    /// Searches only the specified interval; callers must not interpret failure as no real solutions.
    public func solve(lower: Double, upper: Double, intervalTolerance: Double = 1e-10,
                      residualTolerance: Double = 1e-10) -> BracketedRootSolver.Result {
        guard lower.isFinite, upper.isFinite, abs(lower) <= 1_000_000, abs(upper) <= 1_000_000 else { return .invalidInput }
        return BracketedRootSolver.solve(lower: lower, upper: upper, intervalTolerance: intervalTolerance,
                                         residualTolerance: residualTolerance) { x in
            let angle = self.degrees ? x * (.pi / 180) : x
            return (self.function == .sine ? sin(angle) : cos(angle)) - self.target
        }
    }
}

/// Compatibility wrapper for callers that require a sine equation specifically.
public struct NumericSineEquation: Sendable {
    private let equation: NumericTrigonometricEquation
    public var trigonometricEquation: NumericTrigonometricEquation { equation }
    public var constant: String { equation.constant }
    public var degrees: Bool { equation.degrees }
    public static func compile(_ snapshot: EditorSnapshot, degrees: Bool) throws -> Self {
        let equation = try NumericTrigonometricEquation.compile(snapshot, degrees: degrees)
        guard equation.function == .sine else { throw ExactCalculation.Failure.unsupported }
        return Self(equation: equation)
    }
    public func solve(lower: Double, upper: Double, intervalTolerance: Double = 1e-10,
                      residualTolerance: Double = 1e-10) -> BracketedRootSolver.Result {
        equation.solve(lower: lower, upper: upper, intervalTolerance: intervalTolerance, residualTolerance: residualTolerance)
    }
}
