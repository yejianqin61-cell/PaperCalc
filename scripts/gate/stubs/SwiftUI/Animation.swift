public struct Animation: Equatable, Sendable {
    public static var `default`: Animation { Animation() }
    public static var easeIn: Animation { Animation() }
    public static var easeOut: Animation { Animation() }
    public static var easeInOut: Animation { Animation() }
    public static var linear: Animation { Animation() }
    public static var spring: Animation { Animation() }
    public static var bouncy: Animation { Animation() }
    public static var snappy: Animation { Animation() }
    public static var smooth: Animation { Animation() }
    public static func easeIn(duration: TimeInterval) -> Animation { Animation() }
    public static func easeOut(duration: TimeInterval) -> Animation { Animation() }
    public static func easeInOut(duration: TimeInterval) -> Animation { Animation() }
    public static func linear(duration: TimeInterval) -> Animation { Animation() }
    public static func spring(response: Double = 0.5, dampingFraction: Double = 0.825, blendDuration: TimeInterval = 0) -> Animation { Animation() }
    @_disfavoredOverload
    public static func spring(duration: TimeInterval = 0.5, bounce: Double = 0.0, blendDuration: TimeInterval = 0) -> Animation { Animation() }
    public static func snappy(duration: TimeInterval = 0.5, extraBounce: Double = 0.0) -> Animation { Animation() }
    public static func smooth(duration: TimeInterval = 0.5, extraBounce: Double = 0.0) -> Animation { Animation() }
    public static func bouncy(duration: TimeInterval = 0.5, extraBounce: Double = 0.0) -> Animation { Animation() }
    public func delay(_ delay: TimeInterval) -> Animation { self }
    public func speed(_ speed: Double) -> Animation { self }
}

public func withAnimation<Result>(_ animation: Animation? = .default, _ body: () throws -> Result) rethrows -> Result {
    try body()
}

public struct AnyTransition: Sendable {
    public static var identity: AnyTransition { AnyTransition() }
    public static var opacity: AnyTransition { AnyTransition() }
    public static var scale: AnyTransition { AnyTransition() }
    public static var slide: AnyTransition { AnyTransition() }
    public static func scale(scale: CGFloat, anchor: UnitPoint = .center) -> AnyTransition { AnyTransition() }
    public static func move(edge: Edge) -> AnyTransition { AnyTransition() }
    public static func offset(x: CGFloat = 0, y: CGFloat = 0) -> AnyTransition { AnyTransition() }
    public static func push(from edge: Edge) -> AnyTransition { AnyTransition() }
    public static func asymmetric(insertion: AnyTransition, removal: AnyTransition) -> AnyTransition { AnyTransition() }
    public func combined(with other: AnyTransition) -> AnyTransition { self }
    public func animation(_ animation: Animation?) -> AnyTransition { self }
}

public struct ContentTransition: Equatable, Sendable {
    public static var identity: ContentTransition { ContentTransition() }
    public static var opacity: ContentTransition { ContentTransition() }
    public static var interpolate: ContentTransition { ContentTransition() }
    public static func numericText(countsDown: Bool = false) -> ContentTransition { ContentTransition() }
    public static func numericText(value: Double) -> ContentTransition { ContentTransition() }
}

public struct SensoryFeedback: Equatable, Sendable {
    public struct Weight: Equatable, Sendable {
        public static var light: Weight { Weight() }
        public static var medium: Weight { Weight() }
        public static var heavy: Weight { Weight() }
    }
    public struct Flexibility: Equatable, Sendable {
        public static var rigid: Flexibility { Flexibility() }
        public static var solid: Flexibility { Flexibility() }
        public static var soft: Flexibility { Flexibility() }
    }
    public static var success: SensoryFeedback { SensoryFeedback() }
    public static var warning: SensoryFeedback { SensoryFeedback() }
    public static var error: SensoryFeedback { SensoryFeedback() }
    public static var selection: SensoryFeedback { SensoryFeedback() }
    public static var increase: SensoryFeedback { SensoryFeedback() }
    public static var decrease: SensoryFeedback { SensoryFeedback() }
    public static var start: SensoryFeedback { SensoryFeedback() }
    public static var stop: SensoryFeedback { SensoryFeedback() }
    public static var impact: SensoryFeedback { SensoryFeedback() }
    public static func impact(weight: Weight = .medium, intensity: Double = 1.0) -> SensoryFeedback { SensoryFeedback() }
    public static func impact(flexibility: Flexibility, intensity: Double = 1.0) -> SensoryFeedback { SensoryFeedback() }
}

public extension View {
    func animation<V: Equatable>(_ animation: Animation?, value: V) -> some View { _Modified<Self>() }
    func transition(_ transition: AnyTransition) -> some View { _Modified<Self>() }
    func contentTransition(_ transition: ContentTransition) -> some View { _Modified<Self>() }
    func scaleEffect(_ scale: CGFloat, anchor: UnitPoint = .center) -> some View { _Modified<Self>() }
    func scaleEffect(x: CGFloat = 1.0, y: CGFloat = 1.0, anchor: UnitPoint = .center) -> some View { _Modified<Self>() }
    func rotationEffect(_ angle: Angle, anchor: UnitPoint = .center) -> some View { _Modified<Self>() }
    func sensoryFeedback<T: Equatable>(_ feedback: SensoryFeedback, trigger: T) -> some View { _Modified<Self>() }
    func sensoryFeedback<T: Equatable>(_ feedback: SensoryFeedback, trigger: T, condition: @escaping (T, T) -> Bool) -> some View { _Modified<Self>() }
    func sensoryFeedback<T: Equatable>(trigger: T, _ feedback: @escaping (T, T) -> SensoryFeedback?) -> some View { _Modified<Self>() }
}
