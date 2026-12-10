@MainActor @preconcurrency
public protocol Gesture<Value> {
    associatedtype Value
}

public struct GestureMask: OptionSet, Sendable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }
    public static let none = GestureMask([])
    public static let gesture = GestureMask(rawValue: 1)
    public static let subviews = GestureMask(rawValue: 2)
    public static let all: GestureMask = [.gesture, .subviews]
}

public struct Transaction {}

public struct _AnyGesture<Value> {
    public init() {}
}
extension _AnyGesture: Gesture {}

public extension Gesture {
    func onEnded(_ action: @escaping (Value) -> Void) -> _AnyGesture<Value> { _AnyGesture() }
    func updating<S>(_ state: GestureState<S>, body: @escaping (Value, inout S, inout Transaction) -> Void) -> _AnyGesture<Value> { _AnyGesture() }
    func sequenced<Other: Gesture>(before other: Other) -> SequenceGesture<Self, Other> { SequenceGesture() }
    func simultaneously<Other: Gesture>(with other: Other) -> _AnyGesture<Value> { _AnyGesture() }
}

public extension Gesture where Value: Equatable {
    func onChanged(_ action: @escaping (Value) -> Void) -> _AnyGesture<Value> { _AnyGesture() }
}

public struct SequenceGesture<First: Gesture, Second: Gesture> {
    public enum Value {
        case first(First.Value)
        case second(First.Value, Second.Value?)
    }
    public init() {}
}
extension SequenceGesture: Gesture {}
extension SequenceGesture.Value: Equatable where First.Value: Equatable, Second.Value: Equatable {}

public struct LongPressGesture {
    public typealias Value = Bool
    public init(minimumDuration: Double = 0.5, maximumDistance: CGFloat = 10) {}
}
extension LongPressGesture: Gesture {}

public struct DragGesture {
    public struct Value: Equatable, Sendable {
        public var time: Date
        public var location: CGPoint
        public var startLocation: CGPoint
        public var translation: CGSize
        public var predictedEndLocation: CGPoint
        public var predictedEndTranslation: CGSize
    }
    public init(minimumDistance: CGFloat = 10, coordinateSpace: CoordinateSpace = .local) {}
}
extension DragGesture: Gesture {}

public struct MagnifyGesture {
    public struct Value: Equatable, Sendable {
        public var time: Date
        public var magnification: CGFloat
        public var startLocation: CGPoint
    }
    public init(minimumScaleDelta: CGFloat = 0.01) {}
}
extension MagnifyGesture: Gesture {}

public struct TapGesture {
    public typealias Value = Void
    public init(count: Int = 1) {}
}
extension TapGesture: Gesture {}
