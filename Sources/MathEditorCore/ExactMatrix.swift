/// A bounded matrix of exact rational values. Arithmetic failures are propagated;
/// results are never silently rounded.
public struct ExactMatrix: Equatable, Sendable {
    public enum Failure: Error, Equatable { case invalidDimensions, incompatibleDimensions, requiresSquareMatrix, singular, verificationFailed, invalidExponent }
    public let rows: [[String]]
    public var rowCount: Int { rows.count }
    public var columnCount: Int { rows[0].count }

    public init(rows: [[String]]) throws {
        guard (1...6).contains(rows.count), let width = rows.first?.count,
              (1...6).contains(width), rows.allSatisfy({ $0.count == width }) else {
            throw Failure.invalidDimensions
        }
        self.rows = try rows.map { row in try row.map(LinearSystemSolver.normalizedCoefficient) }
    }

    private static func operand(_ value: String) -> FormulaNode {
        let negative = value.hasPrefix("-")
        let parts = (negative ? String(value.dropFirst()) : value).split(separator: "/")
        let node: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), node] : [node], close: .real)
    }

    private static func calculate(_ left: String, _ operation: String, _ right: String) throws -> String {
        try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(left), .operatorSymbol(operation), operand(right)], cursor: Cursor()))
    }

    public func adding(_ other: ExactMatrix) throws -> ExactMatrix {
        try combining(other, operation: "+")
    }
    public func subtracting(_ other: ExactMatrix) throws -> ExactMatrix {
        try combining(other, operation: "-")
    }
    private func combining(_ other: ExactMatrix, operation: String) throws -> ExactMatrix {
        guard rowCount == other.rowCount, columnCount == other.columnCount else { throw Failure.incompatibleDimensions }
        var result = rows
        for i in 0..<rowCount {
            try Task<Never, Never>.checkCancellation()
            for j in 0..<columnCount { result[i][j] = try Self.calculate(rows[i][j], operation, other.rows[i][j]) }
        }
        return try ExactMatrix(rows: result)
    }
    public func scaled(by input: String) throws -> ExactMatrix {
        let scalar = try LinearSystemSolver.normalizedCoefficient(input)
        var result = rows
        for i in 0..<rowCount {
            try Task<Never, Never>.checkCancellation()
            for j in 0..<columnCount { result[i][j] = try Self.calculate(rows[i][j], "*", scalar) }
        }
        return try ExactMatrix(rows: result)
    }

    public func multiplied(by other: ExactMatrix) throws -> ExactMatrix {
        guard columnCount == other.rowCount else { throw Failure.incompatibleDimensions }
        var result = Array(repeating: Array(repeating: "0", count: other.columnCount), count: rowCount)
        for i in 0..<rowCount {
            try Task<Never, Never>.checkCancellation()
            for j in 0..<other.columnCount {
                var sum = "0"
                for k in 0..<columnCount {
                    let product = try Self.calculate(rows[i][k], "*", other.rows[k][j])
                    sum = try Self.calculate(sum, "+", product)
                }
                result[i][j] = sum
            }
        }
        return try ExactMatrix(rows: result)
    }

    /// Sum of the diagonal entries of a square matrix.
    public func trace() throws -> String {
        guard rowCount == columnCount else { throw Failure.requiresSquareMatrix }
        let diagonal = (0..<rowCount).map { rows[$0][$0] }
        do {
            var total = "0"
            for value in diagonal {
                try Task<Never, Never>.checkCancellation()
                total = try Self.calculate(total, "+", value)
            }
            return total
        } catch ExactCalculation.Failure.outOfRange {
            // Try an equivalent order that can avoid integer cancellation overflow.
        }
        let nonnegative = diagonal.filter { !$0.hasPrefix("-") }
        let negative = diagonal.filter { $0.hasPrefix("-") }
        var positiveIndex = 0, negativeIndex = 0
        var total = "0"
        while positiveIndex < nonnegative.count || negativeIndex < negative.count {
            try Task<Never, Never>.checkCancellation()
            let takeNegative = negativeIndex < negative.count &&
                (positiveIndex == nonnegative.count || (total != "0" && !total.hasPrefix("-")))
            let value: String
            if takeNegative { value = negative[negativeIndex]; negativeIndex += 1 }
            else { value = nonnegative[positiveIndex]; positiveIndex += 1 }
            total = try Self.calculate(total, "+", value)
        }
        return total
    }

    public func transposed() throws -> ExactMatrix {
        try ExactMatrix(rows: (0..<columnCount).map { j in (0..<rowCount).map { i in rows[i][j] } })
    }

    /// Integer powers use an identity for exponent zero and an inverse for negative powers.
    public func raised(to exponent: Int) throws -> ExactMatrix {
        guard rowCount == columnCount else { throw Failure.requiresSquareMatrix }
        guard (-10...10).contains(exponent) else { throw Failure.invalidExponent }
        try Task<Never, Never>.checkCancellation()
        let identity = (0..<rowCount).map { i in (0..<rowCount).map { j in i == j ? "1" : "0" } }
        var result = try ExactMatrix(rows: identity)
        var power = exponent < 0 ? try inverted() : self
        var remaining = abs(exponent)
        while remaining > 0 {
            try Task<Never, Never>.checkCancellation()
            if !remaining.isMultiple(of: 2) { result = try result.multiplied(by: power) }
            remaining /= 2
            if remaining > 0 { power = try power.multiplied(by: power) }
        }
        return result
    }

    /// Exact row rank of a square or rectangular matrix.
    public func rank() throws -> Int {
        var work = rows
        var pivot = 0
        for column in 0..<columnCount {
            try Task<Never, Never>.checkCancellation()
            if pivot == rowCount { break }
            guard let selected = (pivot..<rowCount).first(where: { work[$0][column] != "0" }) else { continue }
            if selected != pivot { work.swapAt(selected, pivot) }
            if pivot + 1 < rowCount {
                for row in (pivot + 1)..<rowCount where work[row][column] != "0" {
                    let factor = try Self.calculate(work[row][column], "/", work[pivot][column])
                    work[row][column] = "0"
                    if column + 1 < columnCount {
                        for j in (column + 1)..<columnCount {
                            work[row][j] = try Self.calculate(work[row][j], "-", Self.calculate(factor, "*", work[pivot][j]))
                        }
                    }
                }
            }
            pivot += 1
        }
        return pivot
    }

    /// Gaussian elimination over exact rationals, with row swaps tracked in the sign.
    public func determinant() throws -> String {
        guard rowCount == columnCount else { throw Failure.requiresSquareMatrix }
        var work = rows
        var pivots: [String] = []
        var swapped = false
        for column in 0..<columnCount {
            try Task<Never, Never>.checkCancellation()
            guard let pivotRow = (column..<rowCount).first(where: { work[$0][column] != "0" }) else { return "0" }
            if pivotRow != column { work.swapAt(pivotRow, column); swapped.toggle() }
            let pivot = work[column][column]
            pivots.append(pivot)
            if column + 1 < rowCount {
                for row in (column + 1)..<rowCount where work[row][column] != "0" {
                    let factor = try Self.calculate(work[row][column], "/", pivot)
                    work[row][column] = "0"
                    for j in (column + 1)..<columnCount {
                        work[row][j] = try Self.calculate(work[row][j], "-", Self.calculate(factor, "*", work[column][j]))
                    }
                }
            }
        }
        // Detect singularity before multiplying pivots, so a later zero pivot
        // cannot be hidden by overflow in an earlier partial product.
        // At most six pivots: backtrack when a representable intermediate
        // blocks all remaining factors, allowing reciprocal factors to cancel.
        func product(_ current: String, _ remaining: [String]) throws -> String? {
            try Task<Never, Never>.checkCancellation()
            if remaining.isEmpty {
                do { return swapped ? try Self.calculate("0", "-", current) : current }
                catch ExactCalculation.Failure.outOfRange { return nil }
            }
            var tried = Set<String>()
            for (index, pivot) in remaining.enumerated() where tried.insert(pivot).inserted {
                do {
                    let next = try Self.calculate(current, "*", pivot)
                    var rest = remaining
                    rest.remove(at: index)
                    if let result = try product(next, rest) { return result }
                } catch ExactCalculation.Failure.outOfRange {
                    // Try another order; other errors, including cancellation, propagate.
                }
            }
            return nil
        }
        guard let result = try product("1", pivots) else { throw ExactCalculation.Failure.outOfRange }
        return result
    }

    /// Exact Gauss–Jordan elimination, checked against the original matrix.
    public func inverted() throws -> ExactMatrix {
        guard rowCount == columnCount else { throw Failure.requiresSquareMatrix }
        let n = rowCount
        var left = rows
        var right = (0..<n).map { i in (0..<n).map { j in i == j ? "1" : "0" } }
        for column in 0..<n {
            try Task<Never, Never>.checkCancellation()
            guard let pivotRow = (column..<n).first(where: { left[$0][column] != "0" }) else { throw Failure.singular }
            if pivotRow != column { left.swapAt(pivotRow, column); right.swapAt(pivotRow, column) }
            let pivot = left[column][column]
            for j in 0..<n {
                left[column][j] = try Self.calculate(left[column][j], "/", pivot)
                right[column][j] = try Self.calculate(right[column][j], "/", pivot)
            }
            for i in 0..<n where i != column {
                let factor = left[i][column]
                if factor == "0" { continue }
                for j in 0..<n {
                    left[i][j] = try Self.calculate(left[i][j], "-", Self.calculate(factor, "*", left[column][j]))
                    right[i][j] = try Self.calculate(right[i][j], "-", Self.calculate(factor, "*", right[column][j]))
                }
            }
        }
        let inverse = try ExactMatrix(rows: right)
        let identity = (0..<n).map { i in (0..<n).map { j in i == j ? "1" : "0" } }
        guard try multiplied(by: inverse).rows == identity else { throw Failure.verificationFailed }
        return inverse
    }
}
