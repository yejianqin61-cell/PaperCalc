@_exported import Foundation
@_exported import PlatformShim

public struct UIEdgeInsets: Equatable, Sendable {
    public var top: CGFloat
    public var left: CGFloat
    public var bottom: CGFloat
    public var right: CGFloat

    public init(top: CGFloat, left: CGFloat, bottom: CGFloat, right: CGFloat) {
        self.top = top
        self.left = left
        self.bottom = bottom
        self.right = right
    }

    public static var zero: UIEdgeInsets { UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 0) }
}

public enum UIKeyboardType: Int, Sendable {
    case `default`
    case asciiCapable
    case numbersAndPunctuation
    case URL
    case numberPad
    case phonePad
    case namePhonePad
    case emailAddress
    case decimalPad
}

open class UITraitCollection: NSObject {}

open class UIColor: NSObject, @unchecked Sendable {
    public init?(named name: String, in bundle: Bundle?, compatibleWith traitCollection: UITraitCollection?) { fatalError() }
    public init?(named name: String) { fatalError() }
    public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) { fatalError() }
    public init(white: CGFloat, alpha: CGFloat) { fatalError() }
    open func withAlphaComponent(_ alpha: CGFloat) -> UIColor { fatalError() }
    public static var clear: UIColor { fatalError() }
    public static var black: UIColor { fatalError() }
    public static var white: UIColor { fatalError() }
    public static var red: UIColor { fatalError() }
    public static var systemBlue: UIColor { fatalError() }
    public static var label: UIColor { fatalError() }
    public static var secondaryLabel: UIColor { fatalError() }
    public static var tertiaryLabel: UIColor { fatalError() }
    public static var separator: UIColor { fatalError() }
    public static var systemBackground: UIColor { fatalError() }
    public static var secondarySystemBackground: UIColor { fatalError() }
    public static var tertiarySystemBackground: UIColor { fatalError() }
    public static var systemGroupedBackground: UIColor { fatalError() }
    public static var secondarySystemGroupedBackground: UIColor { fatalError() }
    public static var tertiarySystemGroupedBackground: UIColor { fatalError() }
    public static var systemFill: UIColor { fatalError() }
    public static var secondarySystemFill: UIColor { fatalError() }
    public static var tertiarySystemFill: UIColor { fatalError() }
    public static var systemGray: UIColor { fatalError() }
    public static var systemGray2: UIColor { fatalError() }
    public static var systemGray3: UIColor { fatalError() }
    public static var systemGray4: UIColor { fatalError() }
    public static var systemGray5: UIColor { fatalError() }
    public static var systemGray6: UIColor { fatalError() }
}

open class UIImage: NSObject, @unchecked Sendable {
    public var size: CGSize { fatalError() }
    public func pngData() -> Data? { fatalError() }
}

open class UIPasteboard: NSObject, @unchecked Sendable {
    public static var general: UIPasteboard { fatalError() }
    open var string: String? {
        get { fatalError() }
        set { fatalError() }
    }
}

@MainActor
open class UIResponder: NSObject {}

@MainActor
open class UIView: UIResponder {
    public init(frame: CGRect) { fatalError() }
    nonisolated public override convenience init() { fatalError() }

    open var bounds: CGRect {
        get { fatalError() }
        set { fatalError() }
    }
    open var frame: CGRect {
        get { fatalError() }
        set { fatalError() }
    }
    open var backgroundColor: UIColor? {
        get { fatalError() }
        set { fatalError() }
    }
    open var isUserInteractionEnabled: Bool {
        get { fatalError() }
        set { fatalError() }
    }
    open var alpha: CGFloat {
        get { fatalError() }
        set { fatalError() }
    }
    open var isHidden: Bool {
        get { fatalError() }
        set { fatalError() }
    }
    open var intrinsicContentSize: CGSize { fatalError() }
    open func setNeedsDisplay() { fatalError() }
    open func setNeedsLayout() { fatalError() }
    open func layoutIfNeeded() { fatalError() }
    open func sizeThatFits(_ size: CGSize) -> CGSize { fatalError() }
}

public enum UIUserInterfaceIdiom: Int, Sendable {
    case unspecified = -1
    case phone = 0
    case pad = 1
}

public enum UIDeviceOrientation: Int, Sendable {
    case unknown
    case portrait
    case portraitUpsideDown
    case landscapeLeft
    case landscapeRight
    case faceUp
    case faceDown
}

@MainActor
open class UIDevice: NSObject {
    public static var current: UIDevice { fatalError() }
    open var userInterfaceIdiom: UIUserInterfaceIdiom { fatalError() }
    open var orientation: UIDeviceOrientation { fatalError() }
}

@MainActor
open class UIScreen: NSObject {
    public static var main: UIScreen { fatalError() }
    open var bounds: CGRect { fatalError() }
    open var scale: CGFloat { fatalError() }
}
