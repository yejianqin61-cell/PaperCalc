import MathEditorCore

/// State for the coefficient-entry form. Editing invalidates the previous result.
public struct LinearSystemModel {
    public private(set) var dimension = 2
    public private(set) var rows = Array(repeating: Array(repeating: "", count: 3), count: 2)
    public private(set) var result: String?

    public init() {}

    public mutating func setDimension(_ value: Int) {
        guard (2...3).contains(value), value != dimension else { return }
        dimension = value
        rows = Array(repeating: Array(repeating: "", count: value + 1), count: value)
        result = nil
    }

    public mutating func setValue(_ value: String, row: Int, column: Int) {
        guard rows.indices.contains(row), rows[row].indices.contains(column) else { return }
        rows[row][column] = value
        result = nil
    }

    public mutating func solve() {
        do {
            switch try LinearSystemSolver.solve(augmentedRows: rows) {
            case let .unique(values):
                let names = ["x", "y", "z"]
                result = zip(names, values).map { "\($0) = \($1)" }.joined(separator: "，")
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
