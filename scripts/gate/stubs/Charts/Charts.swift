import SwiftUI

@MainActor @preconcurrency
public protocol ChartContent {
    associatedtype Body: ChartContent
    @ChartContentBuilder var body: Body { get }
}

extension Never: ChartContent {}

public extension ChartContent where Body == Never {
    var body: Never { fatalError() }
}

public struct _PlainChartContent {
    public init() {}
}
extension _PlainChartContent: ChartContent { public typealias Body = Never }

public struct _TupleChartContent<T> {
    public init() {}
}
extension _TupleChartContent: ChartContent { public typealias Body = Never }

public struct _ConditionalChartContent<T, F> {
    public init() {}
}
extension _ConditionalChartContent: ChartContent { public typealias Body = Never }

extension Optional: ChartContent where Wrapped: ChartContent {
    public typealias Body = Never
}

@resultBuilder
public struct ChartContentBuilder {
    public static func buildExpression<C: ChartContent>(_ content: C) -> C { content }
    public static func buildBlock() -> _PlainChartContent { _PlainChartContent() }
    public static func buildBlock<C: ChartContent>(_ content: C) -> C { content }
    @_disfavoredOverload
    public static func buildBlock<each C: ChartContent>(_ content: repeat each C) -> _TupleChartContent<(repeat each C)> { _TupleChartContent() }
    public static func buildOptional<C: ChartContent>(_ content: C?) -> C? { content }
    public static func buildEither<T: ChartContent, F: ChartContent>(first: T) -> _ConditionalChartContent<T, F> { _ConditionalChartContent() }
    public static func buildEither<T: ChartContent, F: ChartContent>(second: F) -> _ConditionalChartContent<T, F> { _ConditionalChartContent() }
}

extension ForEach: ChartContent where Content: ChartContent {
    public typealias Body = Never
}

public extension ForEach where Content: ChartContent {
    init(_ data: Data, id: KeyPath<Data.Element, ID>, @ChartContentBuilder content: @escaping (Data.Element) -> Content) {
        self.init(stubData: data)
    }
}

public struct Chart<Content: ChartContent>: View {
    public typealias Body = Never
    public init(@ChartContentBuilder content: () -> Content) {}
}

public protocol Plottable {}
extension Double: Plottable {}
extension Int: Plottable {}
extension String: Plottable {}
extension Date: Plottable {}

public struct PlottableValue<Value: Plottable> {
    public static func value(_ labelKey: LocalizedStringKey, _ value: Value) -> PlottableValue<Value> { PlottableValue<Value>() }
    @_disfavoredOverload
    public static func value<S: StringProtocol>(_ label: S, _ value: Value) -> PlottableValue<Value> { PlottableValue<Value>() }
}

public struct RuleMark: ChartContent {
    public typealias Body = Never
    public init<X: Plottable>(x: PlottableValue<X>, yStart: CGFloat? = nil, yEnd: CGFloat? = nil) {}
    public init<Y: Plottable>(xStart: CGFloat? = nil, xEnd: CGFloat? = nil, y: PlottableValue<Y>) {}
}

public struct PointMark: ChartContent {
    public typealias Body = Never
    public init<X: Plottable, Y: Plottable>(x: PlottableValue<X>, y: PlottableValue<Y>) {}
}

public struct LineMark: ChartContent {
    public typealias Body = Never
    public init<X: Plottable, Y: Plottable>(x: PlottableValue<X>, y: PlottableValue<Y>) {}
}

public struct AreaMark: ChartContent {
    public typealias Body = Never
    public init<X: Plottable, Y: Plottable>(x: PlottableValue<X>, y: PlottableValue<Y>) {}
}

@available(iOS 18.0, macOS 15.0, *)
public struct LinePlot: ChartContent {
    public typealias Body = Never
    public init(x: LocalizedStringKey, y: LocalizedStringKey, domain: ClosedRange<Double>? = nil, function: @escaping @Sendable (Double) -> Double) {}
}

public struct AnnotationPosition: Sendable {
    public static let automatic = AnnotationPosition()
    public static let overlay = AnnotationPosition()
    public static let top = AnnotationPosition()
    public static let bottom = AnnotationPosition()
    public static let leading = AnnotationPosition()
    public static let trailing = AnnotationPosition()
    public static let topLeading = AnnotationPosition()
    public static let topTrailing = AnnotationPosition()
    public static let bottomLeading = AnnotationPosition()
    public static let bottomTrailing = AnnotationPosition()
}

public struct BasicChartSymbolShape: Sendable {
    public static let circle = BasicChartSymbolShape()
    public static let square = BasicChartSymbolShape()
    public static let diamond = BasicChartSymbolShape()
    public static let triangle = BasicChartSymbolShape()
}

public extension ChartContent {
    func foregroundStyle<S: ShapeStyle>(_ style: S) -> _PlainChartContent { _PlainChartContent() }
    func lineStyle(_ style: StrokeStyle) -> _PlainChartContent { _PlainChartContent() }
    func opacity(_ opacity: Double) -> _PlainChartContent { _PlainChartContent() }
    func symbolSize(_ size: CGFloat) -> _PlainChartContent { _PlainChartContent() }
    func symbol(_ symbol: BasicChartSymbolShape) -> _PlainChartContent { _PlainChartContent() }
    func annotation<C: View>(position: AnnotationPosition = .automatic, alignment: Alignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) -> _PlainChartContent { _PlainChartContent() }
    func accessibilityLabel<S: StringProtocol>(_ label: S) -> _PlainChartContent { _PlainChartContent() }
    func accessibilityValue<S: StringProtocol>(_ value: S) -> _PlainChartContent { _PlainChartContent() }
}

public protocol ScaleDomain {}
extension ClosedRange: ScaleDomain where Bound: Plottable {}

public protocol AxisContent {}
public struct _TupleAxisContent: AxisContent {}

@resultBuilder
public struct AxisContentBuilder {
    public static func buildBlock<C: AxisContent>(_ content: C) -> C { content }
}

public protocol AxisMark {}
public struct _AnyAxisMark: AxisMark {}

@resultBuilder
public struct AxisMarkBuilder {
    public static func buildExpression<C: AxisMark>(_ content: C) -> C { content }
    public static func buildBlock<C: AxisMark>(_ content: C) -> C { content }
    @_disfavoredOverload
    public static func buildBlock<each C: AxisMark>(_ content: repeat each C) -> _AnyAxisMark { _AnyAxisMark() }
}

public struct AxisValue {}

public struct AxisMarkPosition: Sendable {
    public static let automatic = AxisMarkPosition()
    public static let top = AxisMarkPosition()
    public static let bottom = AxisMarkPosition()
    public static let leading = AxisMarkPosition()
    public static let trailing = AxisMarkPosition()
}

public struct AxisMarkValues: Sendable {
    public static let automatic = AxisMarkValues()
    public static func automatic(desiredCount: Int? = nil) -> AxisMarkValues { AxisMarkValues() }
}

public struct AxisMarks<Content: AxisMark>: AxisContent {
    public init(position: AxisMarkPosition = .automatic, values: AxisMarkValues = .automatic, @AxisMarkBuilder content: @escaping (AxisValue) -> Content) {}
}

public struct AxisGridLine: AxisMark {
    public init(centered: Bool? = nil, stroke: StrokeStyle? = nil) {}
}

public struct AxisTick: AxisMark {
    public init(centered: Bool? = nil, stroke: StrokeStyle? = nil) {}
}

public struct AxisValueLabel: AxisMark {
    public init(centered: Bool? = nil) {}
}

public extension AxisMark {
    func foregroundStyle<S: ShapeStyle>(_ style: S) -> _AnyAxisMark { _AnyAxisMark() }
    func font(_ font: Font?) -> _AnyAxisMark { _AnyAxisMark() }
}

public struct ChartProxy {
    public var plotSize: CGSize { fatalError() }
    public func value<P: Plottable>(atX position: CGFloat, as type: P.Type = P.self) -> P? { nil }
    public func value<P: Plottable>(atY position: CGFloat, as type: P.Type = P.self) -> P? { nil }
    public func position<P: Plottable>(forX value: P) -> CGFloat? { nil }
    public func position<P: Plottable>(forY value: P) -> CGFloat? { nil }
}

public struct ChartPlotContent: View {
    public typealias Body = Never
}

public extension View {
    func chartXScale<D: ScaleDomain>(domain: D) -> some View { _Modified<Self>() }
    func chartYScale<D: ScaleDomain>(domain: D) -> some View { _Modified<Self>() }
    func chartLegend(_ visibility: Visibility) -> some View { _Modified<Self>() }
    func chartXAxis<C: AxisContent>(@AxisContentBuilder content: () -> C) -> some View { _Modified<Self>() }
    func chartYAxis<C: AxisContent>(@AxisContentBuilder content: () -> C) -> some View { _Modified<Self>() }
    func chartXAxis(_ visibility: Visibility) -> some View { _Modified<Self>() }
    func chartYAxis(_ visibility: Visibility) -> some View { _Modified<Self>() }
    func chartPlotStyle<C: View>(@ViewBuilder content: @escaping (ChartPlotContent) -> C) -> some View { _Modified<Self>() }
    func chartOverlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: @escaping (ChartProxy) -> V) -> some View { _Modified<Self>() }
}
