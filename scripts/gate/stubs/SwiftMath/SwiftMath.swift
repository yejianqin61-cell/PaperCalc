@_exported import Foundation
import CoreText
#if PAPERCALC_IOS
import UIKit
public typealias MTView = UIView
public typealias MTColor = UIColor
public typealias MTEdgeInsets = UIEdgeInsets
#else
import AppKit
public typealias MTView = NSView
public typealias MTColor = NSColor
public typealias MTEdgeInsets = NSEdgeInsets
#endif

public class MTFont: NSObject {}

public enum MTMathAtomType: Int, Comparable {
    case ordinary = 1
    case number
    case variable
    case largeOperator
    case binaryOperator
    case unaryOperator
    case relation
    case open
    case close
    case fraction
    case radical
    case punctuation
    case placeholder
    case inner
    case underline
    case overline
    case accent
    case boundary = 101
    case space = 201
    case style
    case color
    case textcolor
    case colorBox
    case boxed
    case table = 1001

    public static func < (lhs: MTMathAtomType, rhs: MTMathAtomType) -> Bool { lhs.rawValue < rhs.rawValue }
}

public enum MTLineStyle: Int {
    case display
    case text
    case script
    case scriptOfScript
}

public class MTMathAtom: NSObject {
    public var type = MTMathAtomType.ordinary
    public var subScript: MTMathList?
    public var superScript: MTMathList?
    public var nucleus: String = ""
    public var indexRange = NSRange(location: 0, length: 0)
    public override init() {}
    public init(type: MTMathAtomType, value: String) {}
    public var string: String { fatalError() }
}

public class MTFraction: MTMathAtom {
    public var hasRule: Bool = true
    public var leftDelimiter = ""
    public var rightDelimiter = ""
    public var numerator: MTMathList?
    public var denominator: MTMathList?
    public init(hasRule rule: Bool = true) { super.init() }
}

public class MTRadical: MTMathAtom {
    public var radicand: MTMathList?
    public var degree: MTMathList?
    public override init() { super.init() }
}

public class MTLargeOperator: MTMathAtom {
    public var limits: Bool = false
}

public class MTInner: MTMathAtom {
    public var innerList: MTMathList?
    public var leftBoundary: MTMathAtom?
    public var rightBoundary: MTMathAtom?
    public var delimiterHeight: CGFloat?
    public override init() { super.init() }
}

public class MTMathList: NSObject {
    public var atoms = [MTMathAtom]()
    public var finalized: MTMathList { fatalError() }
    public init(atoms: [MTMathAtom]) {}
    public init(atom: MTMathAtom) {}
    public override init() { super.init() }
    public func add(_ atom: MTMathAtom?) {}
    public func insert(_ atom: MTMathAtom?, at index: Int) {}
    public func append(_ list: MTMathList?) {}
    public func removeLastAtom() {}
    public func removeAtom(at index: Int) {}
    public func removeAtoms(in range: ClosedRange<Int>) {}
}

public class MTDisplay: NSObject {
    public var ascent: CGFloat = 0
    public var descent: CGFloat = 0
    public var width: CGFloat = 0
    public internal(set) var position = CGPoint.zero
    public var range: NSRange = NSMakeRange(0, 0)
    public var hasScript: Bool = false
    public var localTextColor: MTColor?
    public var localBackgroundColor: MTColor?
}

public class MTCTLineDisplay: MTDisplay {
    public var line: CTLine!
    public internal(set) var atoms = [MTMathAtom]()
}

public class MTMathListDisplay: MTDisplay {
    public enum LinePosition: Int {
        case regular
        case ssubscript
        case superscript
    }
    public var type: LinePosition = .regular
    public internal(set) var subDisplays = [MTDisplay]()
    public var index: Int = 0
}

public class MTFractionDisplay: MTDisplay {
    public internal(set) var numerator: MTMathListDisplay?
    public internal(set) var denominator: MTMathListDisplay?
}

public class MTRadicalDisplay: MTDisplay {
    public internal(set) var radicand: MTMathListDisplay?
    public internal(set) var degree: MTMathListDisplay?
}

public class MTGlyphDisplay: MTDisplay {}

public class MTLargeOpLimitsDisplay: MTDisplay {
    public internal(set) var upperLimit: MTMathListDisplay?
    public internal(set) var lowerLimit: MTMathListDisplay?
    public internal(set) var nucleus: MTDisplay?
}

public class MTLineDisplay: MTDisplay {
    public internal(set) var inner: MTMathListDisplay?
}

public class MTAccentDisplay: MTDisplay {
    public internal(set) var accentee: MTMathListDisplay?
    public internal(set) var accent: MTGlyphDisplay?
}

public enum MTMathUILabelMode {
    case display
    case text
}

public enum MTTextAlignment: UInt {
    case left
    case center
    case right
}

public class MTMathListIndex {
    public enum MTMathListSubIndexType: Int {
        case none
        case superscript
        case subscripted
        case numerator
        case denominator
        case radicand
        case degree
        case nucleus
    }
    public var atomIndex: Int = 0
    public var subIndexType: MTMathListSubIndexType = .none
    public var subIndex: MTMathListIndex?
    public init(level0Index: Int) {}
}

public struct MTHitTestResult {
    public let display: MTDisplay
    public let containerList: MTMathListDisplay
    public let index: MTMathListIndex
    public init(display: MTDisplay, containerList: MTMathListDisplay, index: MTMathListIndex) {
        self.display = display
        self.containerList = containerList
        self.index = index
    }
}

public class MTMathUILabel: MTView {
    public var mathList: MTMathList?
    public var latex: String = ""
    public var error: NSError? { fatalError() }
    public var displayErrorInline = true
    public var font: MTFont?
    public var fontSize: CGFloat = 20
    public var textColor: MTColor?
    public var contentInsets: MTEdgeInsets {
        get { fatalError() }
        set { fatalError() }
    }
    public var labelMode: MTMathUILabelMode = .display
    public var textAlignment: MTTextAlignment = .left
    public var displayList: MTMathListDisplay? { fatalError() }
    public var preferredMaxLayoutWidth: CGFloat = 0
}

public extension MTMathUILabel {
    func ensureDisplayLayout() {}
    func mathHitTest(_ point: CGPoint) -> MTHitTestResult? { nil }
}

public extension MTDisplay {
    @MainActor func rect(in label: MTMathUILabel) -> CGRect { .zero }
}

public extension MTMathListDisplay {
    @MainActor func hitTest(_ point: CGPoint, in label: MTMathUILabel) -> MTHitTestResult { fatalError() }
}

public struct MTMathListBuilder {
    public static func build(fromString string: String) -> MTMathList? { nil }
    public static func build(fromString string: String, error: inout NSError?) -> MTMathList? { nil }
    public static func mathListToString(_ ml: MTMathList?) -> String { "" }
}

public class MTMathAtomFactory {
    public static func times() -> MTMathAtom { MTMathAtom() }
    public static func divide() -> MTMathAtom { MTMathAtom() }
    public static func placeholder() -> MTMathAtom { MTMathAtom() }
    public static func placeholderFraction() -> MTFraction { MTFraction() }
    public static func placeholderSquareRoot() -> MTRadical { MTRadical() }
    public static func placeholderRadical() -> MTRadical { MTRadical() }
    public static func atom(forCharacter ch: Character) -> MTMathAtom? { nil }
    public static func atomList(for string: String) -> MTMathList { MTMathList() }
    public static func atom(forLatexSymbol name: String) -> MTMathAtom? { nil }
    public static func operatorWithName(_ name: String, limits: Bool) -> MTLargeOperator { MTLargeOperator() }
    public static func boundary(forDelimiter name: String) -> MTMathAtom? { nil }
    public static func fraction(withNumerator num: MTMathList, denominator denom: MTMathList) -> MTFraction { MTFraction() }
    public static func mathListForCharacters(_ chars: String) -> MTMathList? { nil }
}
