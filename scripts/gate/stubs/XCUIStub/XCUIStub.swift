@_exported import Foundation
@_exported import PlatformShim
#if PAPERCALC_IOS
@_exported import UIKit
#else
@_exported import AppKit
#endif

@preconcurrency @MainActor
open class XCTestCase: NSObject {
    public nonisolated override init() { super.init() }
    open var continueAfterFailure: Bool {
        get { true }
        set {}
    }
    open func setUp() {}
    open func setUpWithError() throws {}
    open func tearDown() {}
    open func tearDownWithError() throws {}
    open func add(_ attachment: XCTAttachment) {}
}

public struct XCTSkip: Error {
    public init(_ message: @autoclosure () -> String? = nil, file: StaticString = #filePath, line: UInt = #line) {}
}

public final class XCTAttachment {
    public enum Lifetime {
        case deleteOnSuccess
        case keepAlways
    }
    public var name: String?
    public var lifetime = Lifetime.deleteOnSuccess
    public init(data: Data, uniformTypeIdentifier identifier: String) {}
    public init(string: String) {}
}

open class XCTestExpectation: NSObject {
    public init(description expectationDescription: String) { super.init() }
    open func fulfill() {}
}

public final class XCTNSPredicateExpectation: XCTestExpectation {
    public init(predicate: NSPredicate, object: Any?) { super.init(description: "") }
}

public enum XCTWaiter {
    public enum Result: Int, Sendable {
        case completed = 1
        case timedOut
        case incorrectOrder
        case invertedFulfillment
        case interrupted
    }
    public static func wait(for expectations: [XCTestExpectation], timeout seconds: TimeInterval, enforceOrder: Bool = false) -> Result { .completed }
}

public extension NSPredicate {
    convenience init(format predicateFormat: String, _ arguments: String...) { self.init(value: true) }
}

public func XCTFail(_ message: String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssert(_ expression: @autoclosure () throws -> Bool, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertTrue(_ expression: @autoclosure () throws -> Bool, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertFalse(_ expression: @autoclosure () throws -> Bool, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertNil(_ expression: @autoclosure () throws -> Any?, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertNotNil(_ expression: @autoclosure () throws -> Any?, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertEqual<T: Equatable>(_ expression1: @autoclosure () throws -> T, _ expression2: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertEqual<T: FloatingPoint>(_ expression1: @autoclosure () throws -> T, _ expression2: @autoclosure () throws -> T, accuracy: T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertNotEqual<T: Equatable>(_ expression1: @autoclosure () throws -> T, _ expression2: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertGreaterThan<T: Comparable>(_ expression1: @autoclosure () throws -> T, _ expression2: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertGreaterThanOrEqual<T: Comparable>(_ expression1: @autoclosure () throws -> T, _ expression2: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertLessThan<T: Comparable>(_ expression1: @autoclosure () throws -> T, _ expression2: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTAssertLessThanOrEqual<T: Comparable>(_ expression1: @autoclosure () throws -> T, _ expression2: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
public func XCTUnwrap<T>(_ expression: @autoclosure () throws -> T?, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) throws -> T { fatalError() }

@preconcurrency @MainActor
public protocol XCUIElementTypeQueryProvider {}

public extension XCUIElementTypeQueryProvider {
    var buttons: XCUIElementQuery { XCUIElementQuery() }
    var staticTexts: XCUIElementQuery { XCUIElementQuery() }
    var textFields: XCUIElementQuery { XCUIElementQuery() }
    var searchFields: XCUIElementQuery { XCUIElementQuery() }
    var textViews: XCUIElementQuery { XCUIElementQuery() }
    var scrollViews: XCUIElementQuery { XCUIElementQuery() }
    var collectionViews: XCUIElementQuery { XCUIElementQuery() }
    var tables: XCUIElementQuery { XCUIElementQuery() }
    var cells: XCUIElementQuery { XCUIElementQuery() }
    var windows: XCUIElementQuery { XCUIElementQuery() }
    var sheets: XCUIElementQuery { XCUIElementQuery() }
    var navigationBars: XCUIElementQuery { XCUIElementQuery() }
    var otherElements: XCUIElementQuery { XCUIElementQuery() }
    var images: XCUIElementQuery { XCUIElementQuery() }
    var switches: XCUIElementQuery { XCUIElementQuery() }
    var segmentedControls: XCUIElementQuery { XCUIElementQuery() }
    var menus: XCUIElementQuery { XCUIElementQuery() }
    var menuItems: XCUIElementQuery { XCUIElementQuery() }
    var alerts: XCUIElementQuery { XCUIElementQuery() }
    var popovers: XCUIElementQuery { XCUIElementQuery() }
    var pickers: XCUIElementQuery { XCUIElementQuery() }
    var keyboards: XCUIElementQuery { XCUIElementQuery() }
    var toolbars: XCUIElementQuery { XCUIElementQuery() }
}

public struct XCUIKeyboardKey: RawRepresentable, Equatable, Sendable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let `return` = XCUIKeyboardKey(rawValue: "return")
    public static let enter = XCUIKeyboardKey(rawValue: "enter")
    public static let delete = XCUIKeyboardKey(rawValue: "delete")
    public static let escape = XCUIKeyboardKey(rawValue: "escape")
    public static let tab = XCUIKeyboardKey(rawValue: "tab")
    public static let space = XCUIKeyboardKey(rawValue: "space")
    public static let leftArrow = XCUIKeyboardKey(rawValue: "leftArrow")
    public static let rightArrow = XCUIKeyboardKey(rawValue: "rightArrow")
    public static let upArrow = XCUIKeyboardKey(rawValue: "upArrow")
    public static let downArrow = XCUIKeyboardKey(rawValue: "downArrow")
}

@preconcurrency @MainActor
public class XCUIElement: NSObject, XCUIElementTypeQueryProvider {
    public enum ElementType: UInt, Sendable {
        case any
        case other
        case button
        case staticText
        case textField
        case searchField
        case textView
        case scrollView
        case collectionView
        case table
        case cell
        case window
        case sheet
        case navigationBar
        case image
        case `switch`
        case segmentedControl
        case menu
        case menuItem
        case alert
    }
    public struct KeyModifierFlags: OptionSet, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static let capsLock = KeyModifierFlags(rawValue: 1)
        public static let shift = KeyModifierFlags(rawValue: 2)
        public static let control = KeyModifierFlags(rawValue: 4)
        public static let option = KeyModifierFlags(rawValue: 8)
        public static let command = KeyModifierFlags(rawValue: 16)
    }

    public var exists: Bool { fatalError() }
    public var isHittable: Bool { fatalError() }
    public var isEnabled: Bool { fatalError() }
    public var isSelected: Bool { fatalError() }
    public var label: String { fatalError() }
    public var identifier: String { fatalError() }
    public var title: String { fatalError() }
    public var placeholderValue: String? { fatalError() }
    public var value: Any? { fatalError() }
    public var frame: CGRect { fatalError() }
    public var firstMatch: XCUIElement { fatalError() }

    public func waitForExistence(timeout: TimeInterval) -> Bool { fatalError() }
    public func waitForNonExistence(timeout: TimeInterval) -> Bool { fatalError() }
    public func typeText(_ text: String) {}
    public func typeKey(_ key: XCUIKeyboardKey, modifierFlags: KeyModifierFlags) {}
    public func typeKey(_ key: String, modifierFlags: KeyModifierFlags) {}
    public func press(forDuration duration: TimeInterval) {}
    public func press(forDuration duration: TimeInterval, thenDragTo otherElement: XCUIElement) {}
    public func swipeUp() {}
    public func swipeDown() {}
    public func swipeLeft() {}
    public func swipeRight() {}
    public func pinch(withScale scale: CGFloat, velocity: CGFloat) {}
    public func coordinate(withNormalizedOffset normalizedOffset: CGVector) -> XCUICoordinate { fatalError() }
    public func descendants(matching type: ElementType) -> XCUIElementQuery { fatalError() }
    public func children(matching type: ElementType) -> XCUIElementQuery { fatalError() }

    #if PAPERCALC_IOS
    public func tap() {}
    public func doubleTap() {}
    #else
    public func click() {}
    public func doubleClick() {}
    public func rightClick() {}
    public func hover() {}
    #endif
}

@preconcurrency @MainActor
public final class XCUIApplication: XCUIElement {
    public override init() { super.init() }
    public init(bundleIdentifier: String) { super.init() }
    public var launchArguments: [String] = []
    public var launchEnvironment: [String: String] = [:]
    public func launch() {}
    public func terminate() {}
    public func activate() {}
}

@preconcurrency @MainActor
public final class XCUIElementQuery: XCUIElementTypeQueryProvider {
    public subscript(identifier: String) -> XCUIElement { fatalError() }
    public var element: XCUIElement { fatalError() }
    public var firstMatch: XCUIElement { fatalError() }
    public var count: Int { fatalError() }
    public var allElementsBoundByIndex: [XCUIElement] { fatalError() }
    public func element(boundBy index: Int) -> XCUIElement { fatalError() }
    public func matching(identifier: String) -> XCUIElementQuery { fatalError() }
    public func matching(_ predicate: NSPredicate) -> XCUIElementQuery { fatalError() }
    public func containing(_ predicate: NSPredicate) -> XCUIElementQuery { fatalError() }
}

@preconcurrency @MainActor
public final class XCUICoordinate {
    public var screenPoint: CGPoint { fatalError() }
    public func withOffset(_ offsetVector: CGVector) -> XCUICoordinate { fatalError() }
    public func press(forDuration duration: TimeInterval) {}
    public func press(forDuration duration: TimeInterval, thenDragTo otherCoordinate: XCUICoordinate) {}
    #if PAPERCALC_IOS
    public func tap() {}
    #else
    public func click() {}
    #endif
}

public final class XCUIScreenshot {
    public var pngRepresentation: Data { fatalError() }
}

@preconcurrency @MainActor
public final class XCUIScreen {
    public static var main: XCUIScreen { fatalError() }
    public func screenshot() -> XCUIScreenshot { fatalError() }
}

#if PAPERCALC_IOS
@preconcurrency @MainActor
public final class XCUIDevice {
    public static var shared: XCUIDevice { fatalError() }
    public var orientation: UIDeviceOrientation {
        get { fatalError() }
        set { fatalError() }
    }
}
#endif
