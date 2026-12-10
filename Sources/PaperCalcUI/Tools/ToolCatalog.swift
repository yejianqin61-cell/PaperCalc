public enum ToolGroup: CaseIterable, Identifiable, Sendable {
    case equations
    case algebra
    case calculus
    case linearAlgebra
    case statistics
    case conversion
    case graphing

    public var id: Self { self }

    public var title: String {
        switch self {
        case .equations: "方程"
        case .algebra: "代数"
        case .calculus: "微积分"
        case .linearAlgebra: "矩阵与向量"
        case .statistics: "统计与概率"
        case .conversion: "换算"
        case .graphing: "图像"
        }
    }
}

public enum CalculatorTool: CaseIterable, Identifiable, Sendable {
    case linearSystem
    case expansion
    case factorization
    case identity
    case rationalCancellation
    case complex
    case limit
    case series
    case antiderivative
    case matrix
    case vector
    case statistics
    case binomial
    case geometric
    case unitConversion
    case graph

    public var id: Self { self }

    public var group: ToolGroup {
        switch self {
        case .linearSystem: .equations
        case .expansion, .factorization, .identity, .rationalCancellation, .complex: .algebra
        case .limit, .series, .antiderivative: .calculus
        case .matrix, .vector: .linearAlgebra
        case .statistics, .binomial, .geometric: .statistics
        case .unitConversion: .conversion
        case .graph: .graphing
        }
    }

    public var title: String {
        switch self {
        case .linearSystem: "方程组"
        case .expansion: "多项式展开"
        case .factorization: "因式分解"
        case .identity: "恒等式化简"
        case .rationalCancellation: "有理式化简"
        case .complex: "复数"
        case .limit: "有限点极限"
        case .series: "零点级数"
        case .antiderivative: "不定积分"
        case .matrix: "矩阵"
        case .vector: "向量"
        case .statistics: "统计"
        case .binomial: "二项分布"
        case .geometric: "几何分布"
        case .unitConversion: "单位换算"
        case .graph: "函数图像"
        }
    }

    public var summary: String {
        switch self {
        case .linearSystem: "解二元或三元一次方程组"
        case .expansion: "把当前公式展开成多项式"
        case .factorization: "把当前多项式分解因式"
        case .identity: "用恒等式化简当前公式"
        case .rationalCancellation: "约分并保留分母条件"
        case .complex: "复数四则运算与平方根"
        case .limit: "求当前公式在一点的极限"
        case .series: "在 x = 0 附近展开当前公式"
        case .antiderivative: "求当前公式的原函数"
        case .matrix: "加减乘、行列式、逆矩阵"
        case .vector: "点积、叉积、模长"
        case .statistics: "均值、方差与线性回归"
        case .binomial: "n 次试验成功 k 次的概率"
        case .geometric: "首次成功出现在第 k 次的概率"
        case .unitConversion: "长度、质量、温度等换算"
        case .graph: "画出当前公式的图像"
        }
    }

    public var symbolName: String {
        switch self {
        case .linearSystem: "equal.circle"
        case .expansion: "arrow.up.left.and.arrow.down.right"
        case .factorization: "arrow.down.right.and.arrow.up.left"
        case .identity: "triangle"
        case .rationalCancellation: "divide"
        case .complex: "i.circle"
        case .limit: "arrow.right.to.line"
        case .series: "sum"
        case .antiderivative: "function"
        case .matrix: "square.grid.3x3"
        case .vector: "arrow.up.right"
        case .statistics: "chart.bar"
        case .binomial: "chart.bar.xaxis"
        case .geometric: "chart.line.downtrend.xyaxis"
        case .unitConversion: "arrow.left.arrow.right"
        case .graph: "chart.xyaxis.line"
        }
    }

    public var usesCurrentFormula: Bool {
        switch self {
        case .expansion, .factorization, .identity, .rationalCancellation, .limit, .series, .antiderivative, .graph:
            true
        case .linearSystem, .complex, .matrix, .vector, .statistics, .binomial, .geometric, .unitConversion:
            false
        }
    }

    public func isEnabled(formulaTooComplex: Bool) -> Bool {
        !(usesCurrentFormula && formulaTooComplex)
    }
}

public struct ToolSection: Identifiable, Equatable, Sendable {
    public let group: ToolGroup
    public let tools: [CalculatorTool]

    public var id: ToolGroup { group }
}

public enum ToolCatalog {
    public static func sections(includingExpansion: Bool) -> [ToolSection] {
        ToolGroup.allCases.compactMap { group in
            let tools = CalculatorTool.allCases.filter {
                $0.group == group && (includingExpansion || $0 != .expansion)
            }
            return tools.isEmpty ? nil : ToolSection(group: group, tools: tools)
        }
    }
}
