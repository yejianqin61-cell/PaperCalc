/// Exact elimination for two or three linear equations with rational or finite-decimal coefficients.
public enum LinearSystemSolver {
    public enum Result: Equatable, Sendable {
        case unique([String])
        case inconsistent
        case infinitelyMany
    }
    public enum Failure: Error, Equatable { case invalidInput }

    private static func operand(_ text: String) -> FormulaNode {
        let negative = text.hasPrefix("-")
        let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
        let value: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), value] : [value], close: .real)
    }
    private static func calculate(_ a: String, _ operation: String, _ b: String) throws -> String {
        try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(a), .operatorSymbol(operation), operand(b)], cursor: Cursor()))
    }
    public static func isValidCoefficient(_ text: String) -> Bool {
        if CalculationVariableStore.validExactValue(text) { return true }
        guard text.utf8.count <= 128 else { return false }
        let unsigned = text.hasPrefix("-") ? String(text.dropFirst()) : text
        let parts = unsigned.split(separator: ".", omittingEmptySubsequences: false)
        return parts.count == 2 && parts.contains(where: { !$0.isEmpty }) &&
            parts.allSatisfy { $0.utf8.allSatisfy { (48...57).contains($0) } }
    }

    /// Normalize a syntactically valid input with the same exact arithmetic used by elimination.
    public static func normalizedCoefficient(_ text: String) throws -> String {
        guard isValidCoefficient(text) else { throw Failure.invalidInput }
        return try calculate(text, "+", "0")
    }

    /// Each row is an augmented row: coefficients followed by the right-hand side.
    /// Arithmetic outside ExactCalculation's bounded rational range throws instead of approximating.
    public static func solve(augmentedRows: [[String]]) throws -> Result {
        let n = augmentedRows.count
        guard (2...3).contains(n), augmentedRows.allSatisfy({ $0.count == n + 1 && $0.allSatisfy(isValidCoefficient) }) else {
            throw Failure.invalidInput
        }
        var rows = try augmentedRows.map { row in try row.map(normalizedCoefficient) }
        var pivotRow = 0
        for column in 0..<n {
            guard let pivot = (pivotRow..<n).first(where: { rows[$0][column] != "0" }) else { continue }
            rows.swapAt(pivotRow, pivot)
            let divisor = rows[pivotRow][column]
            for j in column...n { rows[pivotRow][j] = try calculate(rows[pivotRow][j], "/", divisor) }
            for i in 0..<n where i != pivotRow {
                let factor = rows[i][column]
                if factor == "0" { continue }
                for j in column...n {
                    rows[i][j] = try calculate(rows[i][j], "-", calculate(factor, "*", rows[pivotRow][j]))
                }
            }
            pivotRow += 1
            if pivotRow == n { break }
        }
        if rows.contains(where: { $0.prefix(n).allSatisfy { $0 == "0" } && $0[n] != "0" }) { return .inconsistent }
        guard pivotRow == n else { return .infinitelyMany }
        let values = rows.map { $0[n] }
        // Verify against the original system before exposing a solution.
        for row in augmentedRows {
            var sum = "0"
            for i in 0..<n { sum = try calculate(sum, "+", calculate(row[i], "*", values[i])) }
            guard sum == (try calculate(row[n], "+", "0")) else { throw ExactCalculation.Failure.undefined }
        }
        return .unique(values)
    }
}
