import Foundation

public enum AppearancePreference: String, CaseIterable, Equatable, Hashable, Sendable {
    case system
    case light
    case dark

    private static let defaultsKey = "PaperCalc.appearance"

    public var title: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    public static func load(from defaults: UserDefaults) -> AppearancePreference {
        defaults.string(forKey: defaultsKey).flatMap(AppearancePreference.init(rawValue:)) ?? .system
    }

    public func save(to defaults: UserDefaults) {
        defaults.set(rawValue, forKey: Self.defaultsKey)
    }
}
