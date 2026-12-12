public struct FillStyle: Equatable, Sendable {
    public init(eoFill: Bool = false, antialiased: Bool = true) {}
}

public enum RoundedCornerStyle: Sendable {
    case circular
    case continuous
}

public struct StrokeStyle: Equatable, Sendable {
    public var lineWidth: CGFloat
    public init(lineWidth: CGFloat = 1, lineCap: CGLineCap = .butt, lineJoin: CGLineJoin = .miter, miterLimit: CGFloat = 10, dash: [CGFloat] = [], dashPhase: CGFloat = 0) {
        self.lineWidth = lineWidth
    }
}

public protocol Shape: View, Sendable where Body == Never {
    nonisolated func path(in rect: CGRect) -> Path
}

public extension Shape {
    func fill<S: ShapeStyle>(_ content: S, style: FillStyle = FillStyle()) -> some View { _Modified<Self>() }
    func fill() -> some View { _Modified<Self>() }
    func stroke<S: ShapeStyle>(_ content: S, style: StrokeStyle) -> some View { _Modified<Self>() }
    func stroke<S: ShapeStyle>(_ content: S, lineWidth: CGFloat = 1) -> some View { _Modified<Self>() }
    nonisolated func stroke(style: StrokeStyle) -> _StrokedShape<Self> { _StrokedShape() }
    nonisolated func stroke(lineWidth: CGFloat = 1) -> _StrokedShape<Self> { _StrokedShape() }
    nonisolated func trim(from startFraction: CGFloat = 0, to endFraction: CGFloat = 1) -> _StrokedShape<Self> { _StrokedShape() }
}

public struct _StrokedShape<Base: Sendable>: Sendable {
    public init() {}
}
extension _StrokedShape: Shape {
    public func path(in rect: CGRect) -> Path { Path() }
}

public protocol InsettableShape: Shape {
    associatedtype InsetShape: InsettableShape
    nonisolated func inset(by amount: CGFloat) -> InsetShape
}

public extension InsettableShape {
    func strokeBorder<S: ShapeStyle>(_ content: S, style: StrokeStyle, antialiased: Bool = true) -> some View { _Modified<Self>() }
    func strokeBorder<S: ShapeStyle>(_ content: S, lineWidth: CGFloat = 1, antialiased: Bool = true) -> some View { _Modified<Self>() }
}

public struct Rectangle: Sendable {
    public init() {}
}
extension Rectangle: InsettableShape {
    public typealias Body = Never
    public func path(in rect: CGRect) -> Path { Path() }
    public func inset(by amount: CGFloat) -> Rectangle { self }
}

public struct RoundedRectangle: Sendable {
    public init(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) {}
    public init(cornerSize: CGSize, style: RoundedCornerStyle = .continuous) {}
}
extension RoundedRectangle: InsettableShape {
    public typealias Body = Never
    public func path(in rect: CGRect) -> Path { Path() }
    public func inset(by amount: CGFloat) -> RoundedRectangle { self }
}

public struct Circle: Sendable {
    public init() {}
}
extension Circle: InsettableShape {
    public typealias Body = Never
    public func path(in rect: CGRect) -> Path { Path() }
    public func inset(by amount: CGFloat) -> Circle { self }
}

public struct Capsule: Sendable {
    public init(style: RoundedCornerStyle = .continuous) {}
}
extension Capsule: InsettableShape {
    public typealias Body = Never
    public func path(in rect: CGRect) -> Path { Path() }
    public func inset(by amount: CGFloat) -> Capsule { self }
}

public struct Ellipse: Sendable {
    public init() {}
}
extension Ellipse: InsettableShape {
    public typealias Body = Never
    public func path(in rect: CGRect) -> Path { Path() }
    public func inset(by amount: CGFloat) -> Ellipse { self }
}

public extension Shape where Self == Rectangle {
    static var rect: Rectangle { Rectangle() }
}
public extension Shape where Self == RoundedRectangle {
    static func rect(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) -> RoundedRectangle { RoundedRectangle(cornerRadius: cornerRadius, style: style) }
}
public extension Shape where Self == Circle {
    static var circle: Circle { Circle() }
}
public extension Shape where Self == Capsule {
    static var capsule: Capsule { Capsule() }
}

public struct Path: Equatable, Sendable {
    public init() {}
    public init(_ rect: CGRect) {}
    public init(roundedRect rect: CGRect, cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) {}
    public init(roundedRect rect: CGRect, cornerSize: CGSize, style: RoundedCornerStyle = .continuous) {}
    public init(ellipseIn rect: CGRect) {}
    public init(_ callback: (inout Path) -> Void) {}
    public mutating func move(to end: CGPoint) {}
    public mutating func addLine(to end: CGPoint) {}
    public mutating func addRect(_ rect: CGRect) {}
    public mutating func addEllipse(in rect: CGRect) {}
    public mutating func addQuadCurve(to end: CGPoint, control: CGPoint) {}
    public mutating func addCurve(to end: CGPoint, control1: CGPoint, control2: CGPoint) {}
    public mutating func addArc(center: CGPoint, radius: CGFloat, startAngle: Angle, endAngle: Angle, clockwise: Bool) {}
    public mutating func closeSubpath() {}
}
extension Path: Shape {
    public typealias Body = Never
    public func path(in rect: CGRect) -> Path { self }
}

public struct GraphicsContext {
    public struct Shading: Sendable {
        public static func color(_ color: Color) -> Shading { Shading() }
    }
    public struct ResolvedText {}
    public func fill(_ path: Path, with shading: Shading, style: FillStyle = FillStyle()) {}
    public func stroke(_ path: Path, with shading: Shading, style: StrokeStyle) {}
    public func stroke(_ path: Path, with shading: Shading, lineWidth: CGFloat = 1) {}
    public func resolve(_ text: Text) -> ResolvedText { ResolvedText() }
    public func draw(_ text: ResolvedText, at point: CGPoint, anchor: UnitPoint = .center) {}
    public func draw(_ text: Text, at point: CGPoint, anchor: UnitPoint = .center) {}
}

public struct Canvas<Symbols: View>: View {
    public typealias Body = Never
    public init(stubRenderer: Int) {}
}

public extension Canvas where Symbols == EmptyView {
    init(opaque: Bool = false, rendersAsynchronously: Bool = false, renderer: @escaping (inout GraphicsContext, CGSize) -> Void) { self.init(stubRenderer: 0) }
}
