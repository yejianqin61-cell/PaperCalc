/// A vector of up to six exact rational values.
public struct ExactVector: Equatable, Sendable {
    public enum Failure: Error, Equatable { case invalidDimension, incompatibleDimensions, crossRequiresThreeDimensions, zeroMagnitude }
    public let values: [String]
    public var dimension: Int { values.count }

    public init(_ values: [String]) throws {
        guard (1...6).contains(values.count) else { throw Failure.invalidDimension }
        self.values = try values.map(LinearSystemSolver.normalizedCoefficient)
    }

    public func adding(_ other: ExactVector) throws -> ExactVector {
        guard dimension == other.dimension else { throw Failure.incompatibleDimensions }
        let result = try ExactMatrix(rows: [values]).adding(ExactMatrix(rows: [other.values]))
        return try ExactVector(result.rows[0])
    }
    public func subtracting(_ other: ExactVector) throws -> ExactVector {
        guard dimension == other.dimension else { throw Failure.incompatibleDimensions }
        let result = try ExactMatrix(rows: [values]).subtracting(ExactMatrix(rows: [other.values]))
        return try ExactVector(result.rows[0])
    }
    public func scaled(by scalar: String) throws -> ExactVector {
        let result = try ExactMatrix(rows: [values]).scaled(by: scalar)
        return try ExactVector(result.rows[0])
    }

    public func dot(_ other: ExactVector) throws -> String {
        guard dimension == other.dimension else { throw Failure.incompatibleDimensions }
        let left = try ExactMatrix(rows: [values])
        let right = try ExactMatrix(rows: other.values.map { [$0] })
        return try left.multiplied(by: right).rows[0][0]
    }
    /// Unit vector when the magnitude is representable as a rational number.
    public func normalized() throws -> ExactVector {
        let length = try magnitude()
        guard length != "0" else { throw Failure.zeroMagnitude }
        let rational: String
        do { rational = try LinearSystemSolver.normalizedCoefficient(length) }
        catch LinearSystemSolver.Failure.invalidInput { throw ExactCalculation.Failure.unsupported }
        let parts = rational.split(separator: "/")
        let reciprocal = parts.count == 2 ? "\(parts[1])/\(parts[0])" : "1/\(parts[0])"
        return try scaled(by: reciprocal)
    }
    /// Exact unit-vector components, including supported rationalized radicals.
    public func normalizedComponents() throws -> [String] {
        let length = try magnitude()
        guard length != "0" else { throw Failure.zeroMagnitude }
        if LinearSystemSolver.isValidCoefficient(length) { return try normalized().values }
        let factors = length.split(separator: "*", omittingEmptySubsequences: false)
        let radical: String
        let coefficient: String
        if factors.count == 1 { coefficient = "1"; radical = String(factors[0]) }
        else if factors.count == 2 { coefficient = String(factors[0]); radical = String(factors[1]) }
        else { throw ExactCalculation.Failure.unsupported }
        guard radical.hasPrefix("sqrt("), radical.hasSuffix(")"),
              let radicand = Int64(radical.dropFirst(5).dropLast()), radicand > 1,
              let rational = try? LinearSystemSolver.normalizedCoefficient(coefficient),
              rational != "0", !rational.hasPrefix("-") else { throw ExactCalculation.Failure.unsupported }
        let parts = rational.split(separator: "/")
        let reciprocal = parts.count == 2 ? "\(parts[1])/\(parts[0])" : "1/\(parts[0])"
        let scaled = try ExactMatrix(rows: [values]).scaled(by: reciprocal).scaled(by: "1/\(radicand)").rows[0]
        return scaled.map { value in
            if value == "0" { return "0" }
            if value == "1" { return radical }
            if value == "-1" { return "-" + radical }
            return value + "*" + radical
        }
    }
    /// Exact Euclidean norm when its rational or radical form is supported.
    public func magnitude() throws -> String {
        try Task<Never, Never>.checkCancellation()
        let nonzero = values.filter { $0 != "0" }
        if nonzero.isEmpty { return "0" }
        if nonzero.count == 1 {
            let value = nonzero[0]
            return value.hasPrefix("-") ? String(value.dropFirst()) : value
        }
        do { return try ExactComplex.principalSquareRootText(ofReal: dot(self)) }
        catch let failure as ExactCalculation.Failure where failure == .outOfRange || failure == .unsupported {
            let components: [(numerator: Int64, denominator: Int64)] = values.compactMap { value in
                let parts = value.split(separator: "/")
                guard (1...2).contains(parts.count), let numerator = Int64(parts[0]),
                      let denominator = parts.count == 2 ? Int64(parts[1]) : 1, denominator > 0 else { return nil }
                return (numerator, denominator)
            }
            guard components.count == values.count else { throw ExactCalculation.Failure.outOfRange }
            func gcd(_ a: UInt64, _ b: UInt64) -> UInt64 {
                var x = a, y = b
                while y != 0 { (x, y) = (y, x % y) }
                return x
            }
            var commonDenominator: UInt64 = 1
            for component in components where component.numerator != 0 {
                let denominator = UInt64(component.denominator)
                let (next, overflow) = (commonDenominator / gcd(commonDenominator, denominator)).multipliedReportingOverflow(by: denominator)
                guard !overflow, next <= UInt64(Int64.max) else { throw ExactCalculation.Failure.outOfRange }
                commonDenominator = next
            }
            let denominator = Int64(commonDenominator)
            let numerators: [Int64] = try components.map { component in
                let multiplier = denominator / component.denominator
                let (value, overflow) = component.numerator.multipliedReportingOverflow(by: multiplier)
                guard !overflow else { throw ExactCalculation.Failure.outOfRange }
                return value
            }
            let factor = numerators.reduce(UInt64(0)) { gcd($0, $1.magnitude) }
            guard (factor > 1 || denominator > 1), factor <= UInt64(Int64.max) else { throw failure }
            try Task<Never, Never>.checkCancellation()
            let reduced = try ExactVector(numerators.map { String($0 / Int64(factor)) })
            let root = try ExactComplex.principalSquareRootText(ofReal: reduced.dot(reduced))
            let parts = root.split(separator: "*", omittingEmptySubsequences: false)
            let coefficient: String
            let radical: String?
            if parts.count == 1, root.hasPrefix("sqrt(") {
                coefficient = "1"; radical = root
            } else if parts.count == 2, parts[1].hasPrefix("sqrt(") {
                coefficient = String(parts[0]); radical = String(parts[1])
            } else if parts.count == 1 {
                coefficient = root; radical = nil
            } else { throw ExactCalculation.Failure.unsupported }
            let scale = denominator == 1 ? String(factor) : "\(factor)/\(denominator)"
            let scaled = try ExactMatrix(rows: [[coefficient]]).scaled(by: scale).rows[0][0]
            guard let radical else { return scaled }
            return scaled == "1" ? radical : scaled + "*" + radical
        }
    }

    public func cross(_ other: ExactVector) throws -> ExactVector {
        guard dimension == 3, other.dimension == 3 else { throw Failure.crossRequiresThreeDimensions }
        func negate(_ value: String) -> String {
            if value == "0" { return value }
            return value.hasPrefix("-") ? String(value.dropFirst()) : "-" + value
        }
        let skew = try ExactMatrix(rows: [
            ["0", negate(values[2]), values[1]],
            [values[2], "0", negate(values[0])],
            [negate(values[1]), values[0], "0"]
        ])
        let column = try ExactMatrix(rows: other.values.map { [$0] })
        return try ExactVector(skew.multiplied(by: column).rows.map { $0[0] })
    }
}
