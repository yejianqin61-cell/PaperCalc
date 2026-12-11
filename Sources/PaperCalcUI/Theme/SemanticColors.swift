#if canImport(SwiftUI)
import SwiftUI

#if canImport(UIKit)
import UIKit
import SwiftMath
#elseif canImport(AppKit)
import AppKit
import SwiftMath
#endif

public enum SemanticColors {
    public static let editorBg = Color("editorBg", bundle: .module)
    public static let ink = Color("ink", bundle: .module)
    public static let inkSecondary = Color("inkSecondary", bundle: .module)
    public static let accent = Color("accent", bundle: .module)
    public static let cellLine = Color("cellLine", bundle: .module)
    public static let cellActiveBg = Color("cellActiveBg", bundle: .module)
    public static let cellActiveLine = Color("cellActiveLine", bundle: .module)
    public static let ghost = Color("ghost", bundle: .module)
    public static let error = Color("error", bundle: .module)
    public static let warning = Color("warning", bundle: .module)
    public static let absorbFlash = Color("absorbFlash", bundle: .module)
    public static let screenBg = Color("screenBg", bundle: .module)
    public static let kbBg = Color("kbBg", bundle: .module)
    public static let tabActiveBg = Color("tabActiveBg", bundle: .module)
    public static let tabTrackBg = Color("tabTrackBg", bundle: .module)
    public static let tabPillBg = Color("tabPillBg", bundle: .module)
    public static let keyNumBg = Color("keyNumBg", bundle: .module)
    public static let keyOpBg = Color("keyOpBg", bundle: .module)
    public static let keyStructBg = Color("keyStructBg", bundle: .module)
    public static let keyFnBg = Color("keyFnBg", bundle: .module)
    public static let keyCtlBg = Color("keyCtlBg", bundle: .module)
    public static let keyEqInk = Color("keyEqInk", bundle: .module)
    public static let keyBorder = Color("keyBorder", bundle: .module)

    #if canImport(UIKit)
    public static func mtColor(_ name: String) -> MTColor {
        UIColor(named: name, in: .module, compatibleWith: nil) ?? .label
    }
    #elseif canImport(AppKit)
    public static func mtColor(_ name: String) -> MTColor {
        NSColor(named: NSColor.Name(name), bundle: .module) ?? .labelColor
    }
    #endif
}
#endif
