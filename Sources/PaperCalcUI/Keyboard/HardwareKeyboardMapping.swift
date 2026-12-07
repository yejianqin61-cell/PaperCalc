import Foundation

public enum HardwareKeyboardKey: Equatable, Sendable {
    case character(String), left, right, backspace, enter
}

public struct HardwareKeyboardModifiers: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let command = Self(rawValue: 1 << 0)
    public static let shift = Self(rawValue: 1 << 1)
    public static let control = Self(rawValue: 1 << 2)
    public static let option = Self(rawValue: 1 << 3)
}

/// Only recognized calculator keys are consumed; other shortcuts pass through.
public enum HardwareKeyboardMapping {
    public static func label(for key: HardwareKeyboardKey, modifiers: HardwareKeyboardModifiers = []) -> String? {
        guard !modifiers.contains(.control), !modifiers.contains(.option) else { return nil }
        if modifiers.contains(.command) {
            guard case let .character(text) = key, text.lowercased() == "z" else { return nil }
            return modifiers.contains(.shift) ? "↷" : "↶"
        }
        switch key {
        case .left: return modifiers.contains(.shift) ? nil : "←"
        case .right: return modifiers.contains(.shift) ? nil : "→"
        case .backspace: return "⌫"
        case .enter: return "="
        case let .character(text):
            guard text.count == 1, let character = text.first else { return nil }
            if character.isASCII && character.isNumber { return text }
            switch text {
            case "+", "-", "*", "/", ".", "(", ")", "%", "=": return text
            case "^": return "xⁿ"
            case "x", "X": return "x"
            case "e": return "e"
            case "a", "b", "c", "d", "f": return text.uppercased()
            case "A", "B", "C", "D", "E", "F": return text
            default: return nil
            }
        }
    }
}
