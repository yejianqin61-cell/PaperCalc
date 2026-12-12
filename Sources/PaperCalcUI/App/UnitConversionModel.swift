import MathEditorCore

public struct UnitConversionModel {
    public private(set) var category: ExactUnitConversion.Category = .length
    public private(set) var from: ExactUnitConversion.Unit = .metre
    public private(set) var to: ExactUnitConversion.Unit = .centimetre
    public private(set) var input = ""
    public private(set) var result: String?
    public private(set) var error: String?
    public private(set) var displayPrecision = 10
    public private(set) var isShowingDecimal = false
    private var exactValue: ExactCalculation.Value?
    public var canToggleFormat: Bool { exactValue.map { $0.exact != $0.decimal(significantDigits: displayPrecision) } ?? false }
    public var units: [ExactUnitConversion.Unit] { ExactUnitConversion.Unit.allCases.filter { $0.category == category } }
    public init() {}
    private mutating func invalidate() { result = nil; error = nil; exactValue = nil; isShowingDecimal = false }
    private mutating func render() {
        guard let exactValue else { return }
        result = isShowingDecimal ? "≈\(exactValue.decimal(significantDigits: displayPrecision))" : exactValue.exact
    }
    public mutating func toggleFormat() { guard canToggleFormat else { return }; isShowingDecimal.toggle(); render() }
    public mutating func setDisplayPrecision(_ value: Int) {
        guard ExactCalculation.Value.displayPrecisionRange.contains(value) else { return }
        displayPrecision = value
        if isShowingDecimal { render() }
    }
    public mutating func setCategory(_ value: ExactUnitConversion.Category) {
        category = value
        switch value {
        case .length: from = .metre; to = .centimetre
        case .temperature: from = .celsius; to = .fahrenheit
        case .temperatureDifference: from = .celsiusDifference; to = .fahrenheitDifference
        case .mass: from = .kilogram; to = .gram
        case .time: from = .hour; to = .minute
        case .area: from = .squareMetre; to = .squareCentimetre
        case .volume: from = .litre; to = .millilitre
        case .speed: from = .metrePerSecond; to = .kilometrePerHour
        case .pressure: from = .pascal; to = .kilopascal
        case .energy: from = .joule; to = .kilojoule
        }
        invalidate()
    }
    public mutating func setFrom(_ value: ExactUnitConversion.Unit) { guard value.category == category, from != value else { return }; from = value; invalidate() }
    public mutating func setTo(_ value: ExactUnitConversion.Unit) { guard value.category == category, to != value else { return }; to = value; invalidate() }
    public mutating func setInput(_ value: String) { guard input != value else { return }; input = value; invalidate() }
    public mutating func swapUnits() { (from, to) = (to, from); invalidate() }
    public mutating func calculate() {
        invalidate()
        do {
            let exact = try ExactUnitConversion.convert(input, from: from, to: to)
            let negative = exact.hasPrefix("-")
            let parts = (negative ? String(exact.dropFirst()) : exact).split(separator: "/")
            let node: FormulaNode = parts.count == 1 ? .number(String(parts[0])) : .fraction([.number(String(parts[0]))], [.number(String(parts[1]))])
            let expression: [FormulaNode] = negative ? [.operatorSymbol("-"), node] : [node]
            exactValue = try ExactCalculation.value(for: EditorSnapshot(expression: expression, cursor: Cursor()))
            render()
        }
        catch ExactUnitConversion.Failure.belowAbsoluteZero { error = "温度不能低于绝对零度" }
        catch LinearSystemSolver.Failure.invalidInput { error = "请输入整数、小数或分数，分母不能为零" }
        catch { self.error = "计算超出支持范围" }
    }
}
