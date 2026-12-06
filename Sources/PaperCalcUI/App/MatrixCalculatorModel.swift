import MathEditorCore

/// State for a bounded square-matrix entry form.
public struct MatrixCalculatorModel {
    public enum Operation: String, CaseIterable, Sendable {
        case add = "A + B", multiply = "A × B", transpose = "Aᵀ", determinant = "det(A)", inverse = "A⁻¹"
    }
    public enum Matrix: Sendable { case a, b }
    public struct Cell: Equatable, Sendable {
        public let matrix: Matrix
        public let row: Int
        public let column: Int
    }
    public private(set) var dimension = 2
    public private(set) var operation: Operation = .add
    public private(set) var a = Array(repeating: Array(repeating: "", count: 2), count: 2)
    public private(set) var b = Array(repeating: Array(repeating: "", count: 2), count: 2)
    public private(set) var result: [[String]]?
    public private(set) var error: String?
    public private(set) var invalidCell: Cell?
    private var drafts: [Int: (a: [[String]], b: [[String]])] = [:]
    public init() {}

    private mutating func invalidate() { result = nil; error = nil; invalidCell = nil }
    public mutating func setDimension(_ value: Int) {
        guard (1...6).contains(value), value != dimension else { return }
        func resize(_ source: [[String]]) -> [[String]] {
            (0..<value).map { row in (0..<value).map { column in
                row < source.count && column < source[row].count ? source[row][column] : ""
            } }
        }
        drafts[dimension] = (a, b)
        if let draft = drafts[value] { a = draft.a; b = draft.b }
        else { a = resize(a); b = resize(b) }
        dimension = value; invalidate()
    }
    public mutating func setOperation(_ value: Operation) { operation = value; invalidate() }
    public func value(_ matrix: Matrix, row: Int, column: Int) -> String {
        let data = matrix == .a ? a : b
        guard data.indices.contains(row), data[row].indices.contains(column) else { return "" }
        return data[row][column]
    }
    public mutating func setValue(_ value: String, matrix: Matrix, row: Int, column: Int) {
        guard (0..<dimension).contains(row), (0..<dimension).contains(column) else { return }
        if matrix == .a { a[row][column] = value } else { b[row][column] = value }
        invalidate()
    }
    public mutating func calculate() {
        invalidate()
        let inputs: [(Matrix, [[String]])] = operation == .transpose || operation == .determinant || operation == .inverse ? [(.a, a)] : [(.a, a), (.b, b)]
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
            case .multiply: result = try first.multiplied(by: ExactMatrix(rows: b)).rows
            case .transpose: result = try first.transposed().rows
            case .determinant: result = [[try first.determinant()]]
            case .inverse: result = try first.inverted().rows
            }
        } catch ExactMatrix.Failure.singular { self.error = "矩阵不可逆" }
        catch { self.error = "计算超出支持范围" }
    }
}
