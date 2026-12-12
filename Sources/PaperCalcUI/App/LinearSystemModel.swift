import MathEditorCore

/// State for the coefficient-entry form. Editing invalidates the previous result.
public struct LinearSystemModel {
    public struct Cell: Equatable, Sendable {
        public let row: Int
        public let column: Int
    }
    public private(set) var dimension = 2
    public private(set) var rows = Array(repeating: Array(repeating: "", count: 3), count: 2)
    public private(set) var result: String?
    public private(set) var invalidCell: Cell?
    public private(set) var cellErrorMessage: String?
    public private(set) var displayPrecision = 10
    public private(set) var isShowingDecimal = false
    private var solution: [ExactCalculation.Value]?
    private var drafts: [Int: [[String]]] = [:]
    public var canToggleFormat: Bool {
        solution?.contains { $0.exact != $0.decimal(significantDigits: displayPrecision) } == true
    }

    public init() {}

    public mutating func setDimension(_ value: Int) {
        guard (2...3).contains(value), value != dimension else { return }
        drafts[dimension] = rows
        dimension = value
        rows = drafts[value] ?? Array(repeating: Array(repeating: "", count: value + 1), count: value)
        clearResult()
    }

    public mutating func setValue(_ value: String, row: Int, column: Int) {
        guard rows.indices.contains(row), rows[row].indices.contains(column), rows[row][column] != value else { return }
        rows[row][column] = value
        clearResult()
    }

    public func value(row: Int, column: Int) -> String {
        guard rows.indices.contains(row), rows[row].indices.contains(column) else { return "" }
        return rows[row][column]
    }

    /// Clear only the visible system; the other dimension's draft remains available.
    public mutating func clearCurrent() {
        rows = Array(repeating: Array(repeating: "", count: dimension + 1), count: dimension)
        drafts[dimension] = rows
        clearResult()
    }

    private mutating func clearResult() {
        result = nil
        invalidCell = nil
        cellErrorMessage = nil
        solution = nil
        isShowingDecimal = false
    }

    private func value(_ text: String) throws -> ExactCalculation.Value {
        let negative = text.hasPrefix("-")
        let parts = (negative ? String(text.dropFirst()) : text).split(separator: "/")
        let node: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        let expression: [FormulaNode] = negative ? [.operatorSymbol("-"), node] : [node]
        return try ExactCalculation.value(for: EditorSnapshot(expression: expression, cursor: Cursor()))
    }

    private mutating func renderSolution() {
        guard let solution else { return }
        let names = ["x", "y", "z"]
        result = zip(names, solution).map { name, value in
            isShowingDecimal ? "\(name) ≈ \(value.decimal(significantDigits: displayPrecision))" : "\(name) = \(value.exact)"
        }.joined(separator: "，")
    }

    public mutating func toggleFormat() {
        guard canToggleFormat else { return }
        isShowingDecimal.toggle()
        renderSolution()
    }

    public mutating func setDisplayPrecision(_ precision: Int) {
        guard ExactCalculation.Value.displayPrecisionRange.contains(precision) else { return }
        displayPrecision = precision
        if isShowingDecimal { renderSolution() }
    }

    public mutating func solve() {
        clearResult()
        for (row, values) in rows.enumerated() {
            for (column, input) in values.enumerated() {
                do {
                    _ = try LinearSystemSolver.normalizedCoefficient(input)
                } catch LinearSystemSolver.Failure.invalidInput {
                    invalidCell = Cell(row: row, column: column)
                    cellErrorMessage = "请输入整数、小数或分数，分母不能为零"
                    result = cellErrorMessage
                    return
                } catch {
                    invalidCell = Cell(row: row, column: column)
                    cellErrorMessage = "此数值超出支持范围"
                    result = "计算超出支持范围"
                    return
                }
            }
        }
        do {
            switch try LinearSystemSolver.solve(augmentedRows: rows) {
            case let .unique(values):
                solution = try values.map(value)
                renderSolution()
            case .inconsistent: result = "无解"
            case .infinitelyMany: result = "无穷多解"
            }
        } catch LinearSystemSolver.Failure.invalidInput {
            result = "请输入整数、小数或分数，分母不能为零"
        } catch {
            result = "计算超出支持范围"
        }
    }
}
