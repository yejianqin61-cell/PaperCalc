@MainActor @preconcurrency
public protocol Scene {
    associatedtype Body: Scene
    @SceneBuilder var body: Body { get }
}

extension Never: Scene {}

public extension Scene where Body == Never {
    var body: Never { fatalError() }
}

public struct _ModifiedScene {
    public init() {}
}
extension _ModifiedScene: Scene { public typealias Body = Never }

@resultBuilder
public struct SceneBuilder {
    public static func buildBlock<Content: Scene>(_ content: Content) -> Content { content }
}

public struct WindowGroup<Content: View>: Scene {
    public typealias Body = Never
    public init(@ViewBuilder content: @escaping () -> Content) {}
}

public extension Scene {
    func defaultSize(width: CGFloat, height: CGFloat) -> some Scene { _ModifiedScene() }
}

@MainActor @preconcurrency
public protocol App {
    associatedtype Body: Scene
    @SceneBuilder var body: Body { get }
    init()
}

public extension App {
    static func main() {}
}
