/// Bounded rational conversion between supported units.
public enum ExactUnitConversion {
    public enum Category: String, CaseIterable, Sendable { case length = "长度", temperature = "温度", mass = "质量", time = "时间" }
    public enum Unit: String, CaseIterable, Sendable {
        case metre = "米", centimetre = "厘米", kilometre = "千米"
        case celsius = "摄氏度", fahrenheit = "华氏度", kelvin = "开尔文"
        case kilogram = "千克", gram = "克", milligram = "毫克"
        case second = "秒", minute = "分钟", hour = "小时"
        public var category: Category {
            switch self {
            case .metre, .centimetre, .kilometre: return .length
            case .celsius, .fahrenheit, .kelvin: return .temperature
            case .kilogram, .gram, .milligram: return .mass
            case .second, .minute, .hour: return .time
            }
        }
    }
    public enum Failure: Error, Equatable { case incompatibleUnits, belowAbsoluteZero }
    private static func operand(_ value: String) -> FormulaNode {
        let negative = value.hasPrefix("-")
        let parts = (negative ? String(value.dropFirst()) : value).split(separator: "/")
        let node: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
        return .paren(negative ? [.operatorSymbol("-"), node] : [node], close: .real)
    }
    private static func calculate(_ a: String, _ op: String, _ b: String) throws -> String {
        try ExactCalculation.evaluate(EditorSnapshot(expression: [operand(a), .operatorSymbol(op), operand(b)], cursor: Cursor()))
    }
    public static func convert(_ input: String, from: Unit, to: Unit) throws -> String {
        guard from.category == to.category else { throw Failure.incompatibleUnits }
        let value = try LinearSystemSolver.normalizedCoefficient(input)
        let canonical: String
        switch from {
        case .metre, .kelvin, .kilogram, .second: canonical = value
        case .centimetre: canonical = try calculate(value, "/", "100")
        case .kilometre: canonical = try calculate(value, "*", "1000")
        case .celsius: canonical = try calculate(value, "+", "5463/20")
        case .fahrenheit: canonical = try calculate(calculate(calculate(value, "-", "32"), "*", "5/9"), "+", "5463/20")
        case .gram: canonical = try calculate(value, "/", "1000")
        case .milligram: canonical = try calculate(value, "/", "1000000")
        case .minute: canonical = try calculate(value, "*", "60")
        case .hour: canonical = try calculate(value, "*", "3600")
        }
        if from.category == .temperature && canonical.hasPrefix("-") { throw Failure.belowAbsoluteZero }
        switch to {
        case .metre, .kelvin, .kilogram, .second: return canonical
        case .centimetre: return try calculate(canonical, "*", "100")
        case .kilometre: return try calculate(canonical, "/", "1000")
        case .celsius: return try calculate(canonical, "-", "5463/20")
        case .fahrenheit: return try calculate(calculate(calculate(canonical, "-", "5463/20"), "*", "9/5"), "+", "32")
        case .gram: return try calculate(canonical, "*", "1000")
        case .milligram: return try calculate(canonical, "*", "1000000")
        case .minute: return try calculate(canonical, "/", "60")
        case .hour: return try calculate(canonical, "/", "3600")
        }
    }
}
