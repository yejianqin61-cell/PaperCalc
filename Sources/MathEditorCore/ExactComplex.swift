/// A complex value with bounded exact rational real and imaginary parts.
public struct ExactComplex: Equatable, Sendable {
    public enum Failure: Error, Equatable { case divisionByZero }
    public let real: String
    public let imaginary: String
    public init(real: String, imaginary: String) throws {
        self.real = try LinearSystemSolver.normalizedCoefficient(real)
        self.imaginary = try LinearSystemSolver.normalizedCoefficient(imaginary)
    }
    /// Principal square root of a real rational when its magnitude is a rational square.
    public static func principalSquareRoot(ofReal input: String) throws -> ExactComplex {
        let value = try LinearSystemSolver.normalizedCoefficient(input)
        let negative = value.hasPrefix("-")
        let magnitude = negative ? String(value.dropFirst()) : value
        let expression: [FormulaNode] = [.radical(index: nil, radicand: [operand(magnitude)])]
        let root = try ExactCalculation.evaluate(EditorSnapshot(expression: expression, cursor: Cursor()))
        return try negative ? ExactComplex(real: "0", imaginary: root) : ExactComplex(real: root, imaginary: "0")
    }
    /// Formats a rational root or a bounded, exactly certified radical root.
    public static func principalSquareRootText(ofReal input: String) throws -> String {
        do { return try principalSquareRoot(ofReal: input).formatted }
        catch ExactCalculation.Failure.unsupported {
            let value = try LinearSystemSolver.normalizedCoefficient(input)
            let negative = value.hasPrefix("-")
            let magnitude = negative ? String(value.dropFirst()) : value
            let expression: [FormulaNode] = [.power([.variable("x")], [.number("2")]), .operatorSymbol("="), operand(magnitude)]
            let quadratic = try QuadraticEquationRequest.compile(EditorSnapshot(expression: expression, cursor: Cursor()))
            guard quadratic.roots.count == 2, let positive = quadratic.roots.last, !positive.hasPrefix("-") else {
                throw ExactCalculation.Failure.unsupported
            }
            return positive + (negative ? "i" : "")
        }
    }
    private static func operand(_ value: String) -> FormulaNode {
        let negative = value.hasPrefix("-")
        let parts = (negative ? String(value.dropFirst()) : value).split(separator: "/")
        let node: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), node] : [node], close: .real)
    }
    private static func calculate(_ a: String, _ operation: String, _ b: String) throws -> String {
        try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(a), .operatorSymbol(operation), operand(b)], cursor: Cursor()))
    }
    /// Principal square root when both components are exactly rational.
    public func principalSquareRoot() throws -> ExactComplex {
        if imaginary == "0" { return try Self.principalSquareRoot(ofReal: real) }
        if real == "0" {
            let negative = imaginary.hasPrefix("-")
            let magnitude = negative ? String(imaginary.dropFirst()) : imaginary
            let half = try Self.calculate(magnitude, "/", "2")
            let component = try Self.principalSquareRoot(ofReal: half).real
            let root = try ExactComplex(real: component, imaginary: negative ? "-" + component : component)
            guard try root.multiplied(by: root) == self else { throw ExactCalculation.Failure.undefined }
            return root
        }
        let norm: String
        do {
            let normSquared = try Self.calculate(Self.calculate(real, "*", real), "+", Self.calculate(imaginary, "*", imaginary))
            norm = try Self.principalSquareRoot(ofReal: normSquared).real
        } catch ExactCalculation.Failure.outOfRange {
            let magnitude = try ExactVector([real, imaginary]).magnitude()
            guard LinearSystemSolver.isValidCoefficient(magnitude) else { throw ExactCalculation.Failure.unsupported }
            norm = magnitude
        }
        func halfCombination(_ operation: String) throws -> String {
            do {
                return try Self.calculate(Self.calculate(norm, operation, real), "/", "2")
            } catch ExactCalculation.Failure.outOfRange {
                return try Self.calculate(Self.calculate(norm, "/", "2"), operation, Self.calculate(real, "/", "2"))
            }
        }
        let realSquare = try halfCombination("+")
        let imaginarySquare = try halfCombination("-")
        let rootReal = try Self.principalSquareRoot(ofReal: realSquare).real
        let imaginaryMagnitude = try Self.principalSquareRoot(ofReal: imaginarySquare).real
        let rootImaginary = imaginary.hasPrefix("-") && imaginaryMagnitude != "0" ? "-" + imaginaryMagnitude : imaginaryMagnitude
        let root = try ExactComplex(real: rootReal, imaginary: rootImaginary)
        guard try root.multiplied(by: root) == self else { throw ExactCalculation.Failure.undefined }
        return root
    }
    public func adding(_ other: ExactComplex) throws -> ExactComplex {
        try ExactComplex(real: Self.calculate(real, "+", other.real), imaginary: Self.calculate(imaginary, "+", other.imaginary))
    }
    public func subtracting(_ other: ExactComplex) throws -> ExactComplex {
        try ExactComplex(real: Self.calculate(real, "-", other.real), imaginary: Self.calculate(imaginary, "-", other.imaginary))
    }
    public func multiplied(by other: ExactComplex) throws -> ExactComplex {
        let ac = try Self.calculate(real, "*", other.real), bd = try Self.calculate(imaginary, "*", other.imaginary)
        let ad = try Self.calculate(real, "*", other.imaginary), bc = try Self.calculate(imaginary, "*", other.real)
        return try ExactComplex(real: Self.calculate(ac, "-", bd), imaginary: Self.calculate(ad, "+", bc))
    }
    public func divided(by other: ExactComplex) throws -> ExactComplex {
        guard other.real != "0" || other.imaginary != "0" else { throw Failure.divisionByZero }
        if self == other { return try ExactComplex(real: "1", imaginary: "0") }
        if other.imaginary == "0" {
            return try ExactComplex(real: Self.calculate(real, "/", other.real),
                                    imaginary: Self.calculate(imaginary, "/", other.real))
        }
        if other.real == "0" {
            return try ExactComplex(real: Self.calculate(imaginary, "/", other.imaginary),
                                    imaginary: Self.calculate("0", "-", Self.calculate(real, "/", other.imaginary)))
        }
        do {
            let cc = try Self.calculate(other.real, "*", other.real), dd = try Self.calculate(other.imaginary, "*", other.imaginary)
            let denominator = try Self.calculate(cc, "+", dd)
            let ac = try Self.calculate(real, "*", other.real), bd = try Self.calculate(imaginary, "*", other.imaginary)
            let bc = try Self.calculate(imaginary, "*", other.real), ad = try Self.calculate(real, "*", other.imaginary)
            return try ExactComplex(real: Self.calculate(Self.calculate(ac, "+", bd), "/", denominator),
                                    imaginary: Self.calculate(Self.calculate(bc, "-", ad), "/", denominator))
        } catch ExactCalculation.Failure.outOfRange {
            func component(_ value: String) -> (Int64, UInt64)? {
                let parts = value.split(separator: "/")
                guard (1...2).contains(parts.count), let numerator = Int64(parts[0]),
                      let denominator = parts.count == 2 ? UInt64(parts[1]) : 1, denominator > 0 else { return nil }
                return (numerator, denominator)
            }
            func gcd(_ a: UInt64, _ b: UInt64) -> UInt64 {
                var x = a, y = b
                while y != 0 { (x, y) = (y, x % y) }
                return x
            }
            guard let (c, cDenominator) = component(other.real),
                  let (d, dDenominator) = component(other.imaginary) else { throw ExactCalculation.Failure.outOfRange }
            let (denominator, denominatorOverflow) = (cDenominator / gcd(cDenominator, dDenominator)).multipliedReportingOverflow(by: dDenominator)
            guard !denominatorOverflow, denominator <= UInt64(Int64.max) else { throw ExactCalculation.Failure.outOfRange }
            let (scaledC, cOverflow) = c.multipliedReportingOverflow(by: Int64(denominator / cDenominator))
            let (scaledD, dOverflow) = d.multipliedReportingOverflow(by: Int64(denominator / dDenominator))
            guard !cOverflow, !dOverflow else { throw ExactCalculation.Failure.outOfRange }
            let common = gcd(scaledC.magnitude, scaledD.magnitude)
            guard (common > 1 || denominator > 1), common <= UInt64(Int64.max) else { throw ExactCalculation.Failure.outOfRange }
            let factor = denominator == 1 ? String(common) : "\(common)/\(denominator)"
            let scaledSelf = try ExactComplex(real: Self.calculate(real, "/", factor), imaginary: Self.calculate(imaginary, "/", factor))
            let scaledOther = try ExactComplex(real: String(scaledC / Int64(common)), imaginary: String(scaledD / Int64(common)))
            return try scaledSelf.divided(by: scaledOther)
        }
    }
    public var formatted: String {
        guard imaginary != "0" else { return real }
        let negative = imaginary.hasPrefix("-")
        let magnitude = negative ? String(imaginary.dropFirst()) : imaginary
        let coefficient = magnitude == "1" ? "" : magnitude
        if real == "0" { return (negative ? "-" : "") + coefficient + "i" }
        return real + (negative ? " - " : " + ") + coefficient + "i"
    }
}
