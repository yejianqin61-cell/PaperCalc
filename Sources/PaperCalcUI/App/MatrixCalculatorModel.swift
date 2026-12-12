import Foundation
import MathEditorCore

/// State for bounded rectangular matrix entry.
public struct MatrixCalculatorModel: Sendable {
    public enum Operation: String, CaseIterable, Sendable {
        case add = "A + B", subtract = "A − B", multiply = "A × B", scale = "c × A", power = "Aⁿ", transpose = "Aᵀ", rank = "rank(A)", trace = "迹 tr(A)", determinant = "det(A)", inverse = "A⁻¹"
    }
    public enum Matrix: Sendable { case a, b }
    public struct Cell: Equatable, Sendable {
        public let matrix: Matrix
        public let row: Int
        public let column: Int
    }
    /// Retained for callers that select square matrices.
    public var dimension: Int { a.count }
    public private(set) var operation: Operation = .add
    public private(set) var scalar = ""
    public private(set) var exponent = ""
    public private(set) var a = Array(repeating: Array(repeating: "", count: 2), count: 2)
    public private(set) var b = Array(repeating: Array(repeating: "", count: 2), count: 2)
    public private(set) var result: [[String]]?
    public private(set) var error: String?
    public private(set) var invalidCell: Cell?
    private struct Shape: Hashable, Sendable { let rows: Int; let columns: Int }
    private var aDrafts: [Shape: [[String]]] = [:]
    private var bDrafts: [Shape: [[String]]] = [:]
    public init() {}

    private mutating func invalidate() { result = nil; error = nil; invalidCell = nil }
    public mutating func clearResult() { invalidate() }
    public mutating func setDimension(_ value: Int) {
        guard (1...6).contains(value) else { return }
        setShape(.a, rows: value, columns: value)
        setShape(.b, rows: value, columns: value)
    }
    public func rowCount(_ matrix: Matrix) -> Int { matrix == .a ? a.count : b.count }
    public func columnCount(_ matrix: Matrix) -> Int { matrix == .a ? a[0].count : b[0].count }
    public mutating func setShape(_ matrix: Matrix, rows: Int, columns: Int) {
        guard (1...6).contains(rows), (1...6).contains(columns) else { return }
        let source = matrix == .a ? a : b
        let previous = Shape(rows: source.count, columns: source[0].count)
        let target = Shape(rows: rows, columns: columns)
        guard previous != target else { return }
        func resized() -> [[String]] {
            (0..<rows).map { row in (0..<columns).map { column in
                row < source.count && column < source[row].count ? source[row][column] : ""
            } }
        }
        if matrix == .a { aDrafts[previous] = source; a = aDrafts[target] ?? resized() }
        else { bDrafts[previous] = source; b = bDrafts[target] ?? resized() }
        invalidate()
    }
    public mutating func setOperation(_ value: Operation) { guard operation != value else { return }; operation = value; invalidate() }
    public mutating func setScalar(_ value: String) { guard scalar != value else { return }; scalar = value; invalidate() }
    public mutating func setExponent(_ value: String) { guard exponent != value else { return }; exponent = value; invalidate() }
    public func value(_ matrix: Matrix, row: Int, column: Int) -> String {
        let data = matrix == .a ? a : b
        guard data.indices.contains(row), data[row].indices.contains(column) else { return "" }
        return data[row][column]
    }
    public mutating func setValue(_ value: String, matrix: Matrix, row: Int, column: Int) {
        guard (0..<rowCount(matrix)).contains(row), (0..<columnCount(matrix)).contains(column) else { return }
        if matrix == .a {
            guard a[row][column] != value else { return }
            a[row][column] = value
        } else {
            guard b[row][column] != value else { return }
            b[row][column] = value
        }
        invalidate()
    }
    public mutating func calculate() {
        invalidate()
        if (operation == .add || operation == .subtract) && (rowCount(.a) != rowCount(.b) || columnCount(.a) != columnCount(.b)) {
            error = operation == .add ? "矩阵加法要求行数和列数相同" : "矩阵减法要求行数和列数相同"; return
        }
        if operation == .multiply && columnCount(.a) != rowCount(.b) {
            error = "矩阵乘法要求 A 的列数等于 B 的行数"; return
        }
        if (operation == .determinant || operation == .inverse || operation == .power || operation == .trace) && rowCount(.a) != columnCount(.a) {
            error = "此运算要求矩阵 A 为方阵"; return
        }
        let parsedExponent: Int?
        if operation == .power {
            let trimmed = exponent.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.utf8.count <= 3, let value = Int(trimmed), (-10...10).contains(value) else {
                error = "指数请输入 −10 至 10 的整数"; return
            }
            parsedExponent = value
        } else { parsedExponent = nil }
        let inputs: [(Matrix, [[String]])] = operation == .add || operation == .subtract || operation == .multiply ? [(.a, a), (.b, b)] : [(.a, a)]
        if operation == .scale {
            do { _ = try LinearSystemSolver.normalizedCoefficient(scalar) }
            catch {
                self.error = (error as? LinearSystemSolver.Failure) == .invalidInput ? "系数请输入整数、小数或分数，分母不能为零" : "系数超出支持范围"
                return
            }
        }
        for (matrix, values) in inputs {
            for (row, cells) in values.enumerated() {
                for (column, input) in cells.enumerated() {
                    do { _ = try LinearSystemSolver.normalizedCoefficient(input) }
                    catch {
                        invalidCell = Cell(matrix: matrix, row: row, column: column)
                        self.error = (error as? LinearSystemSolver.Failure) == .invalidInput ? "请输入整数、小数或分数，分母不能为零" : "此数值超出支持范围"
                        return
                    }
                }
            }
        }
        do {
            let first = try ExactMatrix(rows: a)
            switch operation {
            case .add: result = try first.adding(ExactMatrix(rows: b)).rows
            case .subtract: result = try first.subtracting(ExactMatrix(rows: b)).rows
            case .multiply: result = try first.multiplied(by: ExactMatrix(rows: b)).rows
            case .scale: result = try first.scaled(by: scalar).rows
            case .power:
                guard let parsedExponent else { error = "指数请输入 −10 至 10 的整数"; return }
                result = try first.raised(to: parsedExponent).rows
            case .transpose: result = try first.transposed().rows
            case .rank: result = [[String(try first.rank())]]
            case .trace: result = [[try first.trace()]]
            case .determinant: result = [[try first.determinant()]]
            case .inverse: result = try first.inverted().rows
            }
        } catch ExactMatrix.Failure.singular { self.error = "矩阵不可逆" }
        catch { self.error = "计算超出支持范围" }
    }
}
