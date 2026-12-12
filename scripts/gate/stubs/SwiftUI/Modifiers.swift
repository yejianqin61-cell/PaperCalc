#if PAPERCALC_IOS
import UIKit
#endif

public protocol TextSelectability {}
public struct EnabledTextSelectability: TextSelectability { public init() {} }
public struct DisabledTextSelectability: TextSelectability { public init() {} }
public extension TextSelectability where Self == EnabledTextSelectability { static var enabled: EnabledTextSelectability { EnabledTextSelectability() } }
public extension TextSelectability where Self == DisabledTextSelectability { static var disabled: DisabledTextSelectability { DisabledTextSelectability() } }

public struct AccessibilityTraits: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let isButton = AccessibilityTraits(rawValue: 1)
    public static let isHeader = AccessibilityTraits(rawValue: 2)
    public static let isSelected = AccessibilityTraits(rawValue: 4)
    public static let isStaticText = AccessibilityTraits(rawValue: 8)
    public static let updatesFrequently = AccessibilityTraits(rawValue: 16)
    public static let isImage = AccessibilityTraits(rawValue: 32)
    public static let isKeyboardKey = AccessibilityTraits(rawValue: 64)
}

public struct AccessibilityChildBehavior: Sendable {
    public static let ignore = AccessibilityChildBehavior()
    public static let contain = AccessibilityChildBehavior()
    public static let combine = AccessibilityChildBehavior()
}

public enum AccessibilityAdjustmentDirection: Hashable, Sendable {
    case increment
    case decrement
}

public struct ScrollDismissesKeyboardMode: Sendable {
    public static let automatic = ScrollDismissesKeyboardMode()
    public static let immediately = ScrollDismissesKeyboardMode()
    public static let interactively = ScrollDismissesKeyboardMode()
    public static let never = ScrollDismissesKeyboardMode()
}

public struct ScrollIndicatorVisibility: Sendable {
    public static let automatic = ScrollIndicatorVisibility()
    public static let visible = ScrollIndicatorVisibility()
    public static let hidden = ScrollIndicatorVisibility()
    public static let never = ScrollIndicatorVisibility()
}

public protocol ListStyle {}
public struct DefaultListStyle: ListStyle { public init() {} }
public struct PlainListStyle: ListStyle { public init() {} }
public struct InsetListStyle: ListStyle { public init() {} }
public struct SidebarListStyle: ListStyle { public init() {} }
public extension ListStyle where Self == DefaultListStyle { static var automatic: DefaultListStyle { DefaultListStyle() } }
public extension ListStyle where Self == PlainListStyle { static var plain: PlainListStyle { PlainListStyle() } }
public extension ListStyle where Self == InsetListStyle { static var inset: InsetListStyle { InsetListStyle() } }
public extension ListStyle where Self == SidebarListStyle { static var sidebar: SidebarListStyle { SidebarListStyle() } }
#if PAPERCALC_IOS
public struct InsetGroupedListStyle: ListStyle { public init() {} }
public struct GroupedListStyle: ListStyle { public init() {} }
public extension ListStyle where Self == InsetGroupedListStyle { static var insetGrouped: InsetGroupedListStyle { InsetGroupedListStyle() } }
public extension ListStyle where Self == GroupedListStyle { static var grouped: GroupedListStyle { GroupedListStyle() } }
#endif

public protocol FormStyle {}
public struct GroupedFormStyle: FormStyle { public init() {} }
public struct ColumnsFormStyle: FormStyle { public init() {} }
public extension FormStyle where Self == GroupedFormStyle { static var grouped: GroupedFormStyle { GroupedFormStyle() } }
public extension FormStyle where Self == ColumnsFormStyle { static var columns: ColumnsFormStyle { ColumnsFormStyle() } }

#if PAPERCALC_IOS
public struct TextInputAutocapitalization: Sendable {
    public static let never = TextInputAutocapitalization()
    public static let words = TextInputAutocapitalization()
    public static let sentences = TextInputAutocapitalization()
    public static let characters = TextInputAutocapitalization()
}
#endif

public extension View {
    func accessibilityIdentifier(_ identifier: String) -> some View { _Modified<Self>() }
    func accessibilityLabel(_ label: Text) -> some View { _Modified<Self>() }
    func accessibilityLabel(_ labelKey: LocalizedStringKey) -> some View { _Modified<Self>() }
    @_disfavoredOverload
    func accessibilityLabel<S: StringProtocol>(_ label: S) -> some View { _Modified<Self>() }
    func accessibilityValue(_ value: Text) -> some View { _Modified<Self>() }
    func accessibilityValue(_ valueKey: LocalizedStringKey) -> some View { _Modified<Self>() }
    @_disfavoredOverload
    func accessibilityValue<S: StringProtocol>(_ value: S) -> some View { _Modified<Self>() }
    func accessibilityHint(_ hint: Text) -> some View { _Modified<Self>() }
    func accessibilityHint(_ hintKey: LocalizedStringKey) -> some View { _Modified<Self>() }
    @_disfavoredOverload
    func accessibilityHint<S: StringProtocol>(_ hint: S) -> some View { _Modified<Self>() }
    func accessibilityHidden(_ hidden: Bool) -> some View { _Modified<Self>() }
    func accessibilityElement(children: AccessibilityChildBehavior = .ignore) -> some View { _Modified<Self>() }
    func accessibilityAddTraits(_ traits: AccessibilityTraits) -> some View { _Modified<Self>() }
    func accessibilityRemoveTraits(_ traits: AccessibilityTraits) -> some View { _Modified<Self>() }
    func accessibilityAdjustableAction(_ handler: @escaping (AccessibilityAdjustmentDirection) -> Void) -> some View { _Modified<Self>() }
    func accessibilityAction(named name: LocalizedStringKey, _ handler: @escaping () -> Void) -> some View { _Modified<Self>() }
    func accessibilityRepresentation<V: View>(@ViewBuilder representation: () -> V) -> some View { _Modified<Self>() }
    func accessibilitySortPriority(_ sortPriority: Double) -> some View { _Modified<Self>() }

    func padding(_ edges: Edge.Set = .all, _ length: CGFloat? = nil) -> some View { _Modified<Self>() }
    func padding(_ length: CGFloat) -> some View { _Modified<Self>() }
    func padding(_ insets: EdgeInsets) -> some View { _Modified<Self>() }
    func frame(width: CGFloat? = nil, height: CGFloat? = nil, alignment: Alignment = .center) -> some View { _Modified<Self>() }
    func frame(minWidth: CGFloat? = nil, idealWidth: CGFloat? = nil, maxWidth: CGFloat? = nil, minHeight: CGFloat? = nil, idealHeight: CGFloat? = nil, maxHeight: CGFloat? = nil, alignment: Alignment = .center) -> some View { _Modified<Self>() }
    func fixedSize() -> some View { _Modified<Self>() }
    func fixedSize(horizontal: Bool, vertical: Bool) -> some View { _Modified<Self>() }
    func layoutPriority(_ value: Double) -> some View { _Modified<Self>() }
    func offset(x: CGFloat = 0, y: CGFloat = 0) -> some View { _Modified<Self>() }
    func offset(_ offset: CGSize) -> some View { _Modified<Self>() }
    func position(x: CGFloat = 0, y: CGFloat = 0) -> some View { _Modified<Self>() }
    func zIndex(_ value: Double) -> some View { _Modified<Self>() }
    func aspectRatio(_ aspectRatio: CGFloat? = nil, contentMode: ContentMode) -> some View { _Modified<Self>() }
    func scaledToFit() -> some View { _Modified<Self>() }
    func scaledToFill() -> some View { _Modified<Self>() }

    func background<S: ShapeStyle>(_ style: S, ignoresSafeAreaEdges edges: Edge.Set = .all) -> some View { _Modified<Self>() }
    func background<S: ShapeStyle, T: Shape>(_ style: S, in shape: T, fillStyle: FillStyle = FillStyle()) -> some View { _Modified<Self>() }
    func background<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { _Modified<Self>() }
    @_disfavoredOverload
    func background<Background: View>(_ background: Background, alignment: Alignment = .center) -> some View { _Modified<Self>() }
    func overlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { _Modified<Self>() }
    @_disfavoredOverload
    func overlay<Overlay: View>(_ overlay: Overlay, alignment: Alignment = .center) -> some View { _Modified<Self>() }
    func overlay<S: ShapeStyle>(_ style: S, ignoresSafeAreaEdges edges: Edge.Set = .all) -> some View { _Modified<Self>() }

    func foregroundStyle<S: ShapeStyle>(_ style: S) -> some View { _Modified<Self>() }
    func foregroundStyle<S1: ShapeStyle, S2: ShapeStyle>(_ primary: S1, _ secondary: S2) -> some View { _Modified<Self>() }
    func foregroundColor(_ color: Color?) -> some View { _Modified<Self>() }
    func tint(_ tint: Color?) -> some View { _Modified<Self>() }
    func opacity(_ opacity: Double) -> some View { _Modified<Self>() }
    func clipShape<S: Shape>(_ shape: S, style: FillStyle = FillStyle()) -> some View { _Modified<Self>() }
    func clipped(antialiased: Bool = false) -> some View { _Modified<Self>() }
    func cornerRadius(_ radius: CGFloat, antialiased: Bool = true) -> some View { _Modified<Self>() }
    func contentShape<S: Shape>(_ shape: S, eoFill: Bool = false) -> some View { _Modified<Self>() }
    func shadow(color: Color = Color(white: 0, opacity: 0.33), radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> some View { _Modified<Self>() }
    func hidden() -> some View { _Modified<Self>() }

    func font(_ font: Font?) -> some View { _Modified<Self>() }
    func fontWeight(_ weight: Font.Weight?) -> some View { _Modified<Self>() }
    func fontDesign(_ design: Font.Design?) -> some View { _Modified<Self>() }
    func bold(_ isActive: Bool = true) -> some View { _Modified<Self>() }
    func italic(_ isActive: Bool = true) -> some View { _Modified<Self>() }
    func monospacedDigit() -> some View { _Modified<Self>() }
    func monospaced(_ isActive: Bool = true) -> some View { _Modified<Self>() }
    func lineLimit(_ number: Int?) -> some View { _Modified<Self>() }
    func lineLimit(_ limit: ClosedRange<Int>) -> some View { _Modified<Self>() }
    func lineLimit(_ limit: Int, reservesSpace: Bool) -> some View { _Modified<Self>() }
    func lineSpacing(_ lineSpacing: CGFloat) -> some View { _Modified<Self>() }
    func minimumScaleFactor(_ factor: CGFloat) -> some View { _Modified<Self>() }
    func multilineTextAlignment(_ alignment: TextAlignment) -> some View { _Modified<Self>() }
    func textSelection<S: TextSelectability>(_ selectability: S) -> some View { _Modified<Self>() }
    func autocorrectionDisabled(_ disable: Bool = true) -> some View { _Modified<Self>() }
    func imageScale(_ scale: Image.Scale) -> some View { _Modified<Self>() }
    func symbolRenderingMode(_ mode: SymbolRenderingMode?) -> some View { _Modified<Self>() }

    func disabled(_ disabled: Bool) -> some View { _Modified<Self>() }
    func allowsHitTesting(_ enabled: Bool) -> some View { _Modified<Self>() }
    func onTapGesture(count: Int = 1, perform action: @escaping () -> Void) -> some View { _Modified<Self>() }
    func onTapGesture(count: Int = 1, coordinateSpace: CoordinateSpace = .local, perform action: @escaping (CGPoint) -> Void) -> some View { _Modified<Self>() }
    func onLongPressGesture(minimumDuration: Double = 0.5, maximumDistance: CGFloat = 10, perform action: @escaping () -> Void, onPressingChanged: ((Bool) -> Void)? = nil) -> some View { _Modified<Self>() }
    func gesture<T: Gesture>(_ gesture: T, including mask: GestureMask = .all) -> some View { _Modified<Self>() }
    func simultaneousGesture<T: Gesture>(_ gesture: T, including mask: GestureMask = .all) -> some View { _Modified<Self>() }
    func highPriorityGesture<T: Gesture>(_ gesture: T, including mask: GestureMask = .all) -> some View { _Modified<Self>() }

    func onAppear(perform action: (() -> Void)? = nil) -> some View { _Modified<Self>() }
    func onDisappear(perform action: (() -> Void)? = nil) -> some View { _Modified<Self>() }
    func task(priority: TaskPriority = .userInitiated, _ action: @escaping @MainActor @Sendable () async -> Void) -> some View { _Modified<Self>() }
    func onChange<V: Equatable>(of value: V, initial: Bool = false, _ action: @escaping (V, V) -> Void) -> some View { _Modified<Self>() }
    func onChange<V: Equatable>(of value: V, initial: Bool = false, _ action: @escaping () -> Void) -> some View { _Modified<Self>() }
    @available(*, deprecated)
    func onChange<V: Equatable>(of value: V, perform action: @escaping (V) -> Void) -> some View { _Modified<Self>() }

    func id<ID: Hashable>(_ id: ID) -> some View { _Modified<Self>() }
    func tag<V: Hashable>(_ tag: V) -> some View { _Modified<Self>() }
    func environment<V>(_ keyPath: WritableKeyPath<EnvironmentValues, V>, _ value: V) -> some View { _Modified<Self>() }
    func preferredColorScheme(_ colorScheme: ColorScheme?) -> some View { _Modified<Self>() }
    func dynamicTypeSize(_ size: DynamicTypeSize) -> some View { _Modified<Self>() }
    func dynamicTypeSize<T: RangeExpression>(_ range: T) -> some View where T.Bound == DynamicTypeSize { _Modified<Self>() }
    func ignoresSafeArea(_ regions: SafeAreaRegions = .all, edges: Edge.Set = .all) -> some View { _Modified<Self>() }
    func safeAreaInset<V: View>(edge: VerticalEdge, alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> V) -> some View { _Modified<Self>() }
    func safeAreaInset<V: View>(edge: HorizontalEdge, alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> V) -> some View { _Modified<Self>() }

    func buttonStyle<S: PrimitiveButtonStyle>(_ style: S) -> some View { _Modified<Self>() }
    func buttonStyle<S: ButtonStyle>(_ style: S) -> some View { _Modified<Self>() }
    func buttonBorderShape(_ shape: ButtonBorderShape) -> some View { _Modified<Self>() }
    func textFieldStyle<S: TextFieldStyle>(_ style: S) -> some View { _Modified<Self>() }
    func pickerStyle<S: PickerStyle>(_ style: S) -> some View { _Modified<Self>() }
    func labelStyle<S: LabelStyle>(_ style: S) -> some View { _Modified<Self>() }
    func labelsHidden() -> some View { _Modified<Self>() }
    func listStyle<S: ListStyle>(_ style: S) -> some View { _Modified<Self>() }
    func formStyle<S: FormStyle>(_ style: S) -> some View { _Modified<Self>() }
    func controlSize(_ controlSize: ControlSize) -> some View { _Modified<Self>() }

    func listRowBackground<V: View>(_ view: V?) -> some View { _Modified<Self>() }
    func listRowInsets(_ insets: EdgeInsets?) -> some View { _Modified<Self>() }
    func listRowSeparator(_ visibility: Visibility, edges: VerticalEdge.Set = .all) -> some View { _Modified<Self>() }
    func scrollContentBackground(_ visibility: Visibility) -> some View { _Modified<Self>() }
    func scrollDismissesKeyboard(_ mode: ScrollDismissesKeyboardMode) -> some View { _Modified<Self>() }
    func scrollIndicators(_ visibility: ScrollIndicatorVisibility, axes: Axis.Set = [.vertical, .horizontal]) -> some View { _Modified<Self>() }
    func scrollDisabled(_ disabled: Bool) -> some View { _Modified<Self>() }
    func defaultScrollAnchor(_ anchor: UnitPoint?) -> some View { _Modified<Self>() }
    func swipeActions<T: View>(edge: HorizontalEdge = .trailing, allowsFullSwipe: Bool = true, @ViewBuilder content: () -> T) -> some View { _Modified<Self>() }
    func contextMenu<MenuItems: View>(@ViewBuilder menuItems: () -> MenuItems) -> some View { _Modified<Self>() }

    #if PAPERCALC_IOS
    func keyboardType(_ type: UIKeyboardType) -> some View { _Modified<Self>() }
    func textInputAutocapitalization(_ autocapitalization: TextInputAutocapitalization?) -> some View { _Modified<Self>() }
    func statusBarHidden(_ hidden: Bool = true) -> some View { _Modified<Self>() }
    #else
    func help<S: StringProtocol>(_ text: S) -> some View { _Modified<Self>() }
    #endif
}
