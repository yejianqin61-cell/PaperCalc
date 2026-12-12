@_exported import Foundation
@_exported import PlatformShim

@MainActor @preconcurrency
public protocol View {
    associatedtype Body: View
    @ViewBuilder @MainActor @preconcurrency var body: Body { get }
}

extension Never: View {
    public typealias Body = Never
    public var body: Never { fatalError() }
}

public extension View where Body == Never {
    var body: Never { fatalError() }
}

public struct EmptyView: Sendable {
    public init() {}
}
extension EmptyView: View { public typealias Body = Never }

public struct TupleView<T> {
    public init() {}
}
extension TupleView: View { public typealias Body = Never }

public struct _ConditionalContent<TrueContent, FalseContent> {
    public init() {}
}
extension _ConditionalContent: View where TrueContent: View, FalseContent: View { public typealias Body = Never }

public struct AnyView {
    public init<V: View>(_ view: V) {}
    public init<V: View>(erasing view: V) {}
}
extension AnyView: View { public typealias Body = Never }

extension Optional: View where Wrapped: View {
    public typealias Body = Never
}

public struct _Modified<Base> {
    public init() {}
}
extension _Modified: View { public typealias Body = Never }

@resultBuilder
public struct ViewBuilder {
    public static func buildExpression<Content: View>(_ content: Content) -> Content { content }
    public static func buildBlock() -> EmptyView { EmptyView() }
    public static func buildBlock<Content: View>(_ content: Content) -> Content { content }
    @_disfavoredOverload
    public static func buildBlock<each Content: View>(_ content: repeat each Content) -> TupleView<(repeat each Content)> { TupleView() }
    public static func buildOptional<Content: View>(_ content: Content?) -> Content? { content }
    public static func buildEither<T: View, F: View>(first: T) -> _ConditionalContent<T, F> { _ConditionalContent() }
    public static func buildEither<T: View, F: View>(second: F) -> _ConditionalContent<T, F> { _ConditionalContent() }
    public static func buildLimitedAvailability<Content: View>(_ content: Content) -> AnyView { AnyView(content) }
}
