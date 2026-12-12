public struct KeyEquivalent: Equatable, Sendable, ExpressibleByExtendedGraphemeClusterLiteral {
    public let character: Character
    public init(_ character: Character) { self.character = character }
    public init(extendedGraphemeClusterLiteral value: Character) { character = value }
    public static let upArrow = KeyEquivalent("u")
    public static let downArrow = KeyEquivalent("d")
    public static let leftArrow = KeyEquivalent("l")
    public static let rightArrow = KeyEquivalent("r")
    public static let escape = KeyEquivalent("e")
    public static let delete = KeyEquivalent("x")
    public static let deleteForward = KeyEquivalent("f")
    public static let tab = KeyEquivalent("t")
    public static let space = KeyEquivalent(" ")
    public static let `return` = KeyEquivalent("n")
}

public struct EventModifiers: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let capsLock = EventModifiers(rawValue: 1)
    public static let shift = EventModifiers(rawValue: 2)
    public static let control = EventModifiers(rawValue: 4)
    public static let option = EventModifiers(rawValue: 8)
    public static let command = EventModifiers(rawValue: 16)
    public static let numericPad = EventModifiers(rawValue: 32)
}

public struct KeyPress: Sendable {
    public struct Phases: OptionSet, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let down = Phases(rawValue: 1)
        public static let `repeat` = Phases(rawValue: 2)
        public static let up = Phases(rawValue: 4)
        public static let all: Phases = [.down, .repeat, .up]
    }
    public enum Result: Sendable {
        case handled
        case ignored
    }
    public var phase: Phases { fatalError() }
    public var key: KeyEquivalent { fatalError() }
    public var characters: String { fatalError() }
    public var modifiers: EventModifiers { fatalError() }
}

public extension View {
    func focusable(_ isFocusable: Bool = true) -> some View { _Modified<Self>() }
    func focused<Value: Hashable>(_ binding: FocusState<Value>.Binding, equals value: Value) -> some View { _Modified<Self>() }
    func focused(_ condition: FocusState<Bool>.Binding) -> some View { _Modified<Self>() }
    func onKeyPress(phases: KeyPress.Phases = [.down, .repeat], action: @escaping (KeyPress) -> KeyPress.Result) -> some View { _Modified<Self>() }
    func onKeyPress(_ key: KeyEquivalent, action: @escaping () -> KeyPress.Result) -> some View { _Modified<Self>() }
    func keyboardShortcut(_ key: KeyEquivalent, modifiers: EventModifiers = .command) -> some View { _Modified<Self>() }
    func onSubmit(_ action: @escaping () -> Void) -> some View { _Modified<Self>() }
}
