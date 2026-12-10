#if PAPERCALC_IOS
import UIKit
#else
import AppKit
#endif

public protocol ShapeStyle: Sendable {}

public struct Color: Sendable, Hashable, ShapeStyle {
    public init(_ name: String, bundle: Bundle? = nil) {}
    public init(red: Double, green: Double, blue: Double, opacity: Double = 1) {}
    public init(white: Double, opacity: Double = 1) {}
    #if PAPERCALC_IOS
    public init(_ color: UIColor) {}
    public init(uiColor: UIColor) {}
    #else
    public init(_ color: NSColor) {}
    public init(nsColor: NSColor) {}
    #endif
    public func opacity(_ opacity: Double) -> Color { self }
    public static var clear: Color { Color("") }
    public static var black: Color { Color("") }
    public static var white: Color { Color("") }
    public static var gray: Color { Color("") }
    public static var red: Color { Color("") }
    public static var orange: Color { Color("") }
    public static var yellow: Color { Color("") }
    public static var green: Color { Color("") }
    public static var mint: Color { Color("") }
    public static var teal: Color { Color("") }
    public static var cyan: Color { Color("") }
    public static var blue: Color { Color("") }
    public static var indigo: Color { Color("") }
    public static var purple: Color { Color("") }
    public static var pink: Color { Color("") }
    public static var brown: Color { Color("") }
    public static var primary: Color { Color("") }
    public static var secondary: Color { Color("") }
    public static var accentColor: Color { Color("") }
}
extension Color: View { public typealias Body = Never }

public extension ShapeStyle where Self == Color {
    static var clear: Color { Color("") }
    static var black: Color { Color("") }
    static var white: Color { Color("") }
    static var gray: Color { Color("") }
    static var red: Color { Color("") }
    static var orange: Color { Color("") }
    static var yellow: Color { Color("") }
    static var green: Color { Color("") }
    static var mint: Color { Color("") }
    static var teal: Color { Color("") }
    static var cyan: Color { Color("") }
    static var blue: Color { Color("") }
    static var indigo: Color { Color("") }
    static var purple: Color { Color("") }
    static var pink: Color { Color("") }
    static var brown: Color { Color("") }
}

public struct HierarchicalShapeStyle: ShapeStyle {}
public extension ShapeStyle where Self == HierarchicalShapeStyle {
    static var primary: HierarchicalShapeStyle { HierarchicalShapeStyle() }
    static var secondary: HierarchicalShapeStyle { HierarchicalShapeStyle() }
    static var tertiary: HierarchicalShapeStyle { HierarchicalShapeStyle() }
    static var quaternary: HierarchicalShapeStyle { HierarchicalShapeStyle() }
}

public struct Material: ShapeStyle {}
public extension ShapeStyle where Self == Material {
    static var ultraThinMaterial: Material { Material() }
    static var thinMaterial: Material { Material() }
    static var regularMaterial: Material { Material() }
    static var thickMaterial: Material { Material() }
    static var ultraThickMaterial: Material { Material() }
    static var bar: Material { Material() }
}

public struct TintShapeStyle: ShapeStyle {}
public extension ShapeStyle where Self == TintShapeStyle {
    static var tint: TintShapeStyle { TintShapeStyle() }
}

public struct BackgroundStyle: ShapeStyle {}
public extension ShapeStyle where Self == BackgroundStyle {
    static var background: BackgroundStyle { BackgroundStyle() }
}

public struct Font: Hashable, Sendable {
    public struct Weight: Hashable, Sendable {
        public static let ultraLight = Weight()
        public static let thin = Weight()
        public static let light = Weight()
        public static let regular = Weight()
        public static let medium = Weight()
        public static let semibold = Weight()
        public static let bold = Weight()
        public static let heavy = Weight()
        public static let black = Weight()
    }
    public enum Design: Hashable, Sendable {
        case `default`
        case serif
        case rounded
        case monospaced
    }
    public enum TextStyle: CaseIterable, Hashable, Sendable {
        case largeTitle
        case title
        case title2
        case title3
        case headline
        case subheadline
        case body
        case callout
        case footnote
        case caption
        case caption2
    }
    public static let largeTitle = Font()
    public static let title = Font()
    public static let title2 = Font()
    public static let title3 = Font()
    public static let headline = Font()
    public static let subheadline = Font()
    public static let body = Font()
    public static let callout = Font()
    public static let footnote = Font()
    public static let caption = Font()
    public static let caption2 = Font()
    public static func system(size: CGFloat, weight: Weight? = nil, design: Design? = nil) -> Font { Font() }
    public static func system(_ style: TextStyle, design: Design? = nil, weight: Weight? = nil) -> Font { Font() }
    public static func custom(_ name: String, size: CGFloat) -> Font { Font() }
    public static func custom(_ name: String, size: CGFloat, relativeTo textStyle: TextStyle) -> Font { Font() }
    public func weight(_ weight: Weight) -> Font { self }
    public func bold() -> Font { self }
    public func italic() -> Font { self }
    public func monospacedDigit() -> Font { self }
    public func monospaced() -> Font { self }
}
