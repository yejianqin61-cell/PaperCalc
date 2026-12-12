import Foundation

public struct PresentationLaunchOptions: Equatable, Sendable {
    public static let cleanFlag = "--clean-demo"
    public static let darkFlag = "--dark-mode"
    public static let engineProbeFlag = "--engine-demo"
    public static let diagnosticsFlag = "--ui-diagnostics"

    public let isCleanPresentation: Bool
    public let forcesDarkAppearance: Bool
    public let showsEngineProbe: Bool
    public let showsUIDiagnostics: Bool

    public init(arguments: [String]) {
        let clean = arguments.contains(Self.cleanFlag)
        self.isCleanPresentation = clean
        self.forcesDarkAppearance = arguments.contains(Self.darkFlag)
        self.showsEngineProbe = !clean && arguments.contains(Self.engineProbeFlag)
        self.showsUIDiagnostics = !clean && arguments.contains(Self.diagnosticsFlag)
    }

    public static func resetCleanState(
        applicationSupportDirectory: URL?,
        defaults: UserDefaults = .standard,
        fileManager: FileManager = .default
    ) {
        if let support = applicationSupportDirectory {
            let folder = support.appendingPathComponent("PaperCalc", isDirectory: true)
            for name in ["history.json", "pending-history.json", "variables.json"] {
                try? fileManager.removeItem(at: folder.appendingPathComponent(name))
            }
        }
        defaults.removeObject(forKey: "PaperCalc.angleUnit")
        AppearancePreference.system.save(to: defaults)
    }
}
