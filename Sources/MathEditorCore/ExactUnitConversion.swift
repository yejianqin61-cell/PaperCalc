/// Bounded rational conversion between supported units.
public enum ExactUnitConversion {
    public enum Category: String, CaseIterable, Sendable { case length = "长度", temperature = "温度", temperatureDifference = "温差", mass = "质量", time = "时间", area = "面积", volume = "容积", speed = "速度", pressure = "压力", energy = "能量" }
    public enum Unit: String, CaseIterable, Sendable {
        case metre = "米", centimetre = "厘米", kilometre = "千米"
        case inch = "英寸", foot = "英尺", yard = "码", mile = "英里"
        case celsius = "摄氏度", fahrenheit = "华氏度", kelvin = "开尔文"
        case celsiusDifference = "摄氏温差", fahrenheitDifference = "华氏温差", kelvinDifference = "开尔文温差"
        case kilogram = "千克", gram = "克", milligram = "毫克", pound = "磅", ounce = "盎司"
        case second = "秒", minute = "分钟", hour = "小时", day = "天", week = "周"
        case squareMetre = "平方米", squareCentimetre = "平方厘米", squareKilometre = "平方千米"
        case hectare = "公顷", acre = "英亩", squareFoot = "平方英尺"
        case cubicMetre = "立方米", litre = "升", millilitre = "毫升"
        case usLiquidGallon = "美制液体加仑", usLiquidQuart = "美制液体夸脱", usLiquidPint = "美制液体品脱", usFluidOunce = "美制液体盎司"
        case metrePerSecond = "米/秒", kilometrePerHour = "千米/小时", milePerHour = "英里/小时", knot = "节"
        case pascal = "帕", kilopascal = "千帕", megapascal = "兆帕", bar = "巴", standardAtmosphere = "标准大气压", torr = "托"
        case joule = "焦耳", kilojoule = "千焦", wattHour = "瓦时", kilowattHour = "千瓦时"
        case thermochemicalCalorie = "热化学卡", thermochemicalKilocalorie = "热化学千卡"
        public var category: Category {
            switch self {
            case .metre, .centimetre, .kilometre, .inch, .foot, .yard, .mile: return .length
            case .celsius, .fahrenheit, .kelvin: return .temperature
            case .celsiusDifference, .fahrenheitDifference, .kelvinDifference: return .temperatureDifference
            case .kilogram, .gram, .milligram, .pound, .ounce: return .mass
            case .second, .minute, .hour, .day, .week: return .time
            case .squareMetre, .squareCentimetre, .squareKilometre, .hectare, .acre, .squareFoot: return .area
            case .cubicMetre, .litre, .millilitre, .usLiquidGallon, .usLiquidQuart, .usLiquidPint, .usFluidOunce: return .volume
            case .metrePerSecond, .kilometrePerHour, .milePerHour, .knot: return .speed
            case .pascal, .kilopascal, .megapascal, .bar, .standardAtmosphere, .torr: return .pressure
            case .joule, .kilojoule, .wattHour, .kilowattHour, .thermochemicalCalorie, .thermochemicalKilocalorie: return .energy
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
    private static func scale(_ unit: Unit) -> String? {
        switch unit {
        case .metre, .kilogram, .second, .squareMetre, .cubicMetre, .metrePerSecond, .pascal, .joule, .celsiusDifference, .kelvinDifference: return "1"
        case .fahrenheitDifference: return "5/9"
        case .centimetre: return "1/100"
        case .kilometre: return "1000"
        case .inch: return "127/5000"
        case .foot: return "381/1250"
        case .yard: return "1143/1250"
        case .mile: return "201168/125"
        case .gram: return "1/1000"
        case .milligram: return "1/1000000"
        case .pound: return "45359237/100000000"
        case .ounce: return "45359237/1600000000"
        case .minute: return "60"
        case .hour: return "3600"
        case .day: return "86400"
        case .week: return "604800"
        case .squareCentimetre: return "1/10000"
        case .squareKilometre: return "1000000"
        case .hectare: return "10000"
        case .acre: return "316160658/78125"
        case .squareFoot: return "145161/1562500"
        case .litre: return "1/1000"
        case .millilitre: return "1/1000000"
        case .usLiquidGallon: return "473176473/125000000000"
        case .usLiquidQuart: return "473176473/500000000000"
        case .usLiquidPint: return "473176473/1000000000000"
        case .usFluidOunce: return "473176473/16000000000000"
        case .kilometrePerHour: return "5/18"
        case .milePerHour: return "1397/3125"
        case .knot: return "463/900"
        case .kilopascal: return "1000"
        case .megapascal: return "1000000"
        case .bar: return "100000"
        case .standardAtmosphere: return "101325"
        case .torr: return "20265/152"
        case .kilojoule: return "1000"
        case .wattHour: return "3600"
        case .kilowattHour: return "3600000"
        case .thermochemicalCalorie: return "523/125"
        case .thermochemicalKilocalorie: return "4184"
        case .celsius, .fahrenheit, .kelvin: return nil
        }
    }
    // Compare a normalized negative rational with the absolute-zero threshold
    // using full-width products, so validation cannot overflow Int64.
    private static func belowAbsoluteZero(_ value: String, unit: Unit) -> Bool {
        guard value.hasPrefix("-") else { return false }
        if unit == .kelvin { return true }
        let parts = value.dropFirst().split(separator: "/")
        guard let numerator = UInt64(parts[0]),
              let denominator = parts.count == 1 ? UInt64(1) : UInt64(parts[1]) else { return false }
        let threshold: (UInt64, UInt64) = unit == .celsius ? (5463, 20) : (45967, 100)
        let left = numerator.multipliedFullWidth(by: threshold.1)
        let right = threshold.0.multipliedFullWidth(by: denominator)
        return left.high > right.high || (left.high == right.high && left.low > right.low)
    }
    public static func convert(_ input: String, from: Unit, to: Unit) throws -> String {
        guard from.category == to.category else { throw Failure.incompatibleUnits }
        let value = try LinearSystemSolver.normalizedCoefficient(input)
        if from.category == .temperature && belowAbsoluteZero(value, unit: from) { throw Failure.belowAbsoluteZero }
        if from == to { return value }
        if from == .celsius && to == .fahrenheit {
            do { return try calculate(calculate(value, "*", "9/5"), "+", "32") }
            catch ExactCalculation.Failure.outOfRange { /* Try the canonical route below. */ }
        }
        if from == .fahrenheit && to == .celsius {
            do { return try calculate(calculate(value, "-", "32"), "*", "5/9") }
            catch ExactCalculation.Failure.outOfRange { /* Try the canonical route below. */ }
        }
        if let source = scale(from), let destination = scale(to) {
            do { return try calculate(value, "*", calculate(source, "/", destination)) }
            catch ExactCalculation.Failure.outOfRange { /* Try the canonical route below. */ }
        }
        let canonical: String
        switch from {
        case .metre, .kelvin, .kilogram, .second, .squareMetre, .cubicMetre, .metrePerSecond, .pascal, .joule, .celsiusDifference, .kelvinDifference: canonical = value
        case .fahrenheitDifference: canonical = try calculate(value, "*", "5/9")
        case .centimetre: canonical = try calculate(value, "/", "100")
        case .kilometre: canonical = try calculate(value, "*", "1000")
        case .inch: canonical = try calculate(value, "*", "127/5000")
        case .foot: canonical = try calculate(value, "*", "381/1250")
        case .yard: canonical = try calculate(value, "*", "1143/1250")
        case .mile: canonical = try calculate(value, "*", "201168/125")
        case .celsius: canonical = try calculate(value, "+", "5463/20")
        case .fahrenheit: canonical = try calculate(calculate(calculate(value, "-", "32"), "*", "5/9"), "+", "5463/20")
        case .gram: canonical = try calculate(value, "/", "1000")
        case .milligram: canonical = try calculate(value, "/", "1000000")
        case .pound: canonical = try calculate(value, "*", "45359237/100000000")
        case .ounce: canonical = try calculate(value, "*", "45359237/1600000000")
        case .minute: canonical = try calculate(value, "*", "60")
        case .hour: canonical = try calculate(value, "*", "3600")
        case .day: canonical = try calculate(value, "*", "86400")
        case .week: canonical = try calculate(value, "*", "604800")
        case .squareCentimetre: canonical = try calculate(value, "/", "10000")
        case .squareKilometre: canonical = try calculate(value, "*", "1000000")
        case .hectare: canonical = try calculate(value, "*", "10000")
        case .acre: canonical = try calculate(value, "*", "316160658/78125")
        case .squareFoot: canonical = try calculate(value, "*", "145161/1562500")
        case .litre: canonical = try calculate(value, "/", "1000")
        case .millilitre: canonical = try calculate(value, "/", "1000000")
        case .usLiquidGallon: canonical = try calculate(value, "*", "473176473/125000000000")
        case .usLiquidQuart: canonical = try calculate(value, "*", "473176473/500000000000")
        case .usLiquidPint: canonical = try calculate(value, "*", "473176473/1000000000000")
        case .usFluidOunce: canonical = try calculate(value, "*", "473176473/16000000000000")
        case .kilometrePerHour: canonical = try calculate(value, "*", "5/18")
        case .milePerHour: canonical = try calculate(value, "*", "1397/3125")
        case .knot: canonical = try calculate(value, "*", "463/900")
        case .kilopascal: canonical = try calculate(value, "*", "1000")
        case .megapascal: canonical = try calculate(value, "*", "1000000")
        case .bar: canonical = try calculate(value, "*", "100000")
        case .standardAtmosphere: canonical = try calculate(value, "*", "101325")
        case .torr: canonical = try calculate(value, "*", "20265/152")
        case .kilojoule: canonical = try calculate(value, "*", "1000")
        case .wattHour: canonical = try calculate(value, "*", "3600")
        case .kilowattHour: canonical = try calculate(value, "*", "3600000")
        case .thermochemicalCalorie: canonical = try calculate(value, "*", "523/125")
        case .thermochemicalKilocalorie: canonical = try calculate(value, "*", "4184")
        }
        switch to {
        case .metre, .kelvin, .kilogram, .second, .squareMetre, .cubicMetre, .metrePerSecond, .pascal, .joule, .celsiusDifference, .kelvinDifference: return canonical
        case .fahrenheitDifference: return try calculate(canonical, "*", "9/5")
        case .centimetre: return try calculate(canonical, "*", "100")
        case .kilometre: return try calculate(canonical, "/", "1000")
        case .inch: return try calculate(canonical, "/", "127/5000")
        case .foot: return try calculate(canonical, "/", "381/1250")
        case .yard: return try calculate(canonical, "/", "1143/1250")
        case .mile: return try calculate(canonical, "/", "201168/125")
        case .celsius: return try calculate(canonical, "-", "5463/20")
        case .fahrenheit: return try calculate(calculate(calculate(canonical, "-", "5463/20"), "*", "9/5"), "+", "32")
        case .gram: return try calculate(canonical, "*", "1000")
        case .milligram: return try calculate(canonical, "*", "1000000")
        case .pound: return try calculate(canonical, "/", "45359237/100000000")
        case .ounce: return try calculate(canonical, "/", "45359237/1600000000")
        case .minute: return try calculate(canonical, "/", "60")
        case .hour: return try calculate(canonical, "/", "3600")
        case .day: return try calculate(canonical, "/", "86400")
        case .week: return try calculate(canonical, "/", "604800")
        case .squareCentimetre: return try calculate(canonical, "*", "10000")
        case .squareKilometre: return try calculate(canonical, "/", "1000000")
        case .hectare: return try calculate(canonical, "/", "10000")
        case .acre: return try calculate(canonical, "/", "316160658/78125")
        case .squareFoot: return try calculate(canonical, "/", "145161/1562500")
        case .litre: return try calculate(canonical, "*", "1000")
        case .millilitre: return try calculate(canonical, "*", "1000000")
        case .usLiquidGallon: return try calculate(canonical, "/", "473176473/125000000000")
        case .usLiquidQuart: return try calculate(canonical, "/", "473176473/500000000000")
        case .usLiquidPint: return try calculate(canonical, "/", "473176473/1000000000000")
        case .usFluidOunce: return try calculate(canonical, "/", "473176473/16000000000000")
        case .kilometrePerHour: return try calculate(canonical, "/", "5/18")
        case .milePerHour: return try calculate(canonical, "/", "1397/3125")
        case .knot: return try calculate(canonical, "/", "463/900")
        case .kilopascal: return try calculate(canonical, "/", "1000")
        case .megapascal: return try calculate(canonical, "/", "1000000")
        case .bar: return try calculate(canonical, "/", "100000")
        case .standardAtmosphere: return try calculate(canonical, "/", "101325")
        case .torr: return try calculate(canonical, "/", "20265/152")
        case .kilojoule: return try calculate(canonical, "/", "1000")
        case .wattHour: return try calculate(canonical, "/", "3600")
        case .kilowattHour: return try calculate(canonical, "/", "3600000")
        case .thermochemicalCalorie: return try calculate(canonical, "/", "523/125")
        case .thermochemicalKilocalorie: return try calculate(canonical, "/", "4184")
        }
    }
}
