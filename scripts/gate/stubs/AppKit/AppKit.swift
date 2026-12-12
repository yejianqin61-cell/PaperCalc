@_exported import Foundation
@_exported import PlatformShim

open class NSColor: NSObject, @unchecked Sendable {
    public typealias Name = String
    public init?(named name: NSColor.Name, bundle: Bundle?) { fatalError() }
    public init?(named name: NSColor.Name) { fatalError() }
    public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) { fatalError() }
    public init(white: CGFloat, alpha: CGFloat) { fatalError() }
    open func withAlphaComponent(_ alpha: CGFloat) -> NSColor { fatalError() }
    public static var clear: NSColor { fatalError() }
    public static var black: NSColor { fatalError() }
    public static var white: NSColor { fatalError() }
    public static var red: NSColor { fatalError() }
    public static var labelColor: NSColor { fatalError() }
    public static var secondaryLabelColor: NSColor { fatalError() }
    public static var tertiaryLabelColor: NSColor { fatalError() }
    public static var separatorColor: NSColor { fatalError() }
    public static var windowBackgroundColor: NSColor { fatalError() }
    public static var controlBackgroundColor: NSColor { fatalError() }
    public static var textBackgroundColor: NSColor { fatalError() }
    public static var underPageBackgroundColor: NSColor { fatalError() }
    public static var controlAccentColor: NSColor { fatalError() }
}

open class NSImage: NSObject, @unchecked Sendable {
    public var size: CGSize { fatalError() }
}

open class NSPasteboard: NSObject, @unchecked Sendable {
    public struct PasteboardType: Hashable, Sendable {
        public static let string = PasteboardType()
    }
    public static var general: NSPasteboard { fatalError() }
    @discardableResult open func clearContents() -> Int { fatalError() }
    @discardableResult open func setString(_ string: String, forType dataType: PasteboardType) -> Bool { fatalError() }
}

@MainActor
open class NSResponder: NSObject {}

@MainActor
open class NSView: NSResponder {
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
    open var needsLayout: Bool {
        get { fatalError() }
        set { fatalError() }
    }
    open var needsDisplay: Bool {
        get { fatalError() }
        set { fatalError() }
    }
    open var alphaValue: CGFloat {
        get { fatalError() }
        set { fatalError() }
    }
    open var isHidden: Bool {
        get { fatalError() }
        set { fatalError() }
    }
    open var intrinsicContentSize: CGSize { fatalError() }
    open func layoutSubtreeIfNeeded() { fatalError() }
}
