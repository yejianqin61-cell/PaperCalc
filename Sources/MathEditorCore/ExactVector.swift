/// A vector of up to six exact rational values.
public struct ExactVector: Equatable, Sendable {
    public enum Failure: Error, Equatable { case invalidDimension, incompatibleDimensions, crossRequiresThreeDimensions }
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
        catch ExactCalculation.Failure.outOfRange {
            let integers = values.compactMap(Int64.init)
            guard integers.count == values.count else { throw ExactCalculation.Failure.outOfRange }
            func gcd(_ a: UInt64, _ b: UInt64) -> UInt64 {
                var x = a, y = b
                while y != 0 { (x, y) = (y, x % y) }
                return x
            }
            let factor = integers.reduce(UInt64(0)) { gcd($0, $1.magnitude) }
            guard factor > 1, factor <= UInt64(Int64.max) else { throw ExactCalculation.Failure.outOfRange }
            try Task<Never, Never>.checkCancellation()
            let reduced = try ExactVector(integers.map { String($0 / Int64(factor)) })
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
            let scaled = try ExactMatrix(rows: [[coefficient]]).scaled(by: String(factor)).rows[0][0]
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
