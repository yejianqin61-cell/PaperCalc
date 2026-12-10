public struct PresentationDetent: Hashable, Sendable {
    let key: String
    public static var medium: PresentationDetent { PresentationDetent(key: "medium") }
    public static var large: PresentationDetent { PresentationDetent(key: "large") }
    public static func fraction(_ fraction: CGFloat) -> PresentationDetent { PresentationDetent(key: "fraction") }
    public static func height(_ height: CGFloat) -> PresentationDetent { PresentationDetent(key: "height") }
}

public struct SearchFieldPlacement: Sendable {
    public static let automatic = SearchFieldPlacement()
    public static let toolbar = SearchFieldPlacement()
    public static let sidebar = SearchFieldPlacement()
    #if PAPERCALC_IOS
    public static let navigationBarDrawer = SearchFieldPlacement()
    public struct NavigationBarDrawerDisplayMode: Sendable {
        public static let automatic = NavigationBarDrawerDisplayMode()
        public static let always = NavigationBarDrawerDisplayMode()
    }
    public static func navigationBarDrawer(displayMode: NavigationBarDrawerDisplayMode) -> SearchFieldPlacement { SearchFieldPlacement() }
    #endif
}

#if PAPERCALC_IOS
public struct NavigationBarItem {
    public enum TitleDisplayMode: Sendable {
        case automatic
        case inline
        case large
    }
}
#endif

public struct ToolbarPlacement: Sendable {
    public static let automatic = ToolbarPlacement()
    #if PAPERCALC_IOS
    public static let navigationBar = ToolbarPlacement()
    public static let bottomBar = ToolbarPlacement()
    public static let tabBar = ToolbarPlacement()
    #else
    public static let windowToolbar = ToolbarPlacement()
    #endif
}

public struct ToolbarItemPlacement: Sendable {
    public static let automatic = ToolbarItemPlacement()
    public static let principal = ToolbarItemPlacement()
    public static let navigation = ToolbarItemPlacement()
    public static let primaryAction = ToolbarItemPlacement()
    public static let secondaryAction = ToolbarItemPlacement()
    public static let status = ToolbarItemPlacement()
    public static let confirmationAction = ToolbarItemPlacement()
    public static let cancellationAction = ToolbarItemPlacement()
    public static let destructiveAction = ToolbarItemPlacement()
    public static let keyboard = ToolbarItemPlacement()
    #if PAPERCALC_IOS
    public static let topBarLeading = ToolbarItemPlacement()
    public static let topBarTrailing = ToolbarItemPlacement()
    public static let navigationBarLeading = ToolbarItemPlacement()
    public static let navigationBarTrailing = ToolbarItemPlacement()
    public static let bottomBar = ToolbarItemPlacement()
    #endif
}

@MainActor @preconcurrency
public protocol ToolbarContent {
    associatedtype Body: ToolbarContent
    @ToolbarContentBuilder var body: Body { get }
}

extension Never: ToolbarContent {}

public extension ToolbarContent where Body == Never {
    var body: Never { fatalError() }
}

public struct ToolbarItem<ID, Content: View> {
    public init(stubContent: Content) {}
}
extension ToolbarItem: ToolbarContent { public typealias Body = Never }

public extension ToolbarItem where ID == Void {
    init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) { fatalError() }
}

public struct ToolbarItemGroup<Content: View> {
    public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) {}
}
extension ToolbarItemGroup: ToolbarContent { public typealias Body = Never }

public struct _TupleToolbarContent<T> {
    public init() {}
}
extension _TupleToolbarContent: ToolbarContent { public typealias Body = Never }

@resultBuilder
public struct ToolbarContentBuilder {
    public static func buildExpression<C: ToolbarContent>(_ content: C) -> C { content }
    public static func buildBlock<C: ToolbarContent>(_ content: C) -> C { content }
    @_disfavoredOverload
    public static func buildBlock<each C: ToolbarContent>(_ content: repeat each C) -> _TupleToolbarContent<(repeat each C)> { _TupleToolbarContent() }
}

public extension View {
    func sheet<Content: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> Content) -> some View { _Modified<Self>() }
    func sheet<Item: Identifiable, Content: View>(item: Binding<Item?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (Item) -> Content) -> some View { _Modified<Self>() }
    #if PAPERCALC_IOS
    func fullScreenCover<Content: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> Content) -> some View { _Modified<Self>() }
    func fullScreenCover<Item: Identifiable, Content: View>(item: Binding<Item?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (Item) -> Content) -> some View { _Modified<Self>() }
    func navigationBarTitleDisplayMode(_ displayMode: NavigationBarItem.TitleDisplayMode) -> some View { _Modified<Self>() }
    func navigationBarHidden(_ hidden: Bool) -> some View { _Modified<Self>() }
    #endif
    func presentationDetents(_ detents: Set<PresentationDetent>) -> some View { _Modified<Self>() }
    func presentationDetents(_ detents: Set<PresentationDetent>, selection: Binding<PresentationDetent>) -> some View { _Modified<Self>() }
    func presentationDragIndicator(_ visibility: Visibility) -> some View { _Modified<Self>() }
    func presentationCornerRadius(_ cornerRadius: CGFloat?) -> some View { _Modified<Self>() }
    func interactiveDismissDisabled(_ isDisabled: Bool = true) -> some View { _Modified<Self>() }

    func navigationTitle(_ title: Text) -> some View { _Modified<Self>() }
    func navigationTitle(_ titleKey: LocalizedStringKey) -> some View { _Modified<Self>() }
    @_disfavoredOverload
    func navigationTitle<S: StringProtocol>(_ title: S) -> some View { _Modified<Self>() }
    func toolbar<Content: View>(@ViewBuilder content: () -> Content) -> some View { _Modified<Self>() }
    func toolbar<Content: ToolbarContent>(@ToolbarContentBuilder content: () -> Content) -> some View { _Modified<Self>() }
    func toolbar(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View { _Modified<Self>() }
    func toolbarBackground(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View { _Modified<Self>() }
    func navigationDestination<V: View>(isPresented: Binding<Bool>, @ViewBuilder destination: () -> V) -> some View { _Modified<Self>() }

    func searchable(text: Binding<String>, placement: SearchFieldPlacement = .automatic, prompt: Text? = nil) -> some View { _Modified<Self>() }
    func searchable(text: Binding<String>, placement: SearchFieldPlacement = .automatic, prompt: LocalizedStringKey) -> some View { _Modified<Self>() }
    @_disfavoredOverload
    func searchable<S: StringProtocol>(text: Binding<String>, placement: SearchFieldPlacement = .automatic, prompt: S) -> some View { _Modified<Self>() }

    func alert<A: View>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A) -> some View { _Modified<Self>() }
    func confirmationDialog<A: View>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, @ViewBuilder actions: () -> A) -> some View { _Modified<Self>() }
}
