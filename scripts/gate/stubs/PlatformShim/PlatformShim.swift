import Foundation

public enum CGLineCap: Int32, Sendable {
    case butt
    case round
    case square
}

public enum CGLineJoin: Int32, Sendable {
    case miter
    case round
    case bevel
}

public struct CGVector: Equatable, Sendable {
    public var dx: CGFloat
    public var dy: CGFloat

    public init(dx: CGFloat, dy: CGFloat) {
        self.dx = dx
        self.dy = dy
    }

    public static var zero: CGVector { CGVector(dx: 0, dy: 0) }
}

public final class NSMapTable<KeyType: AnyObject, ObjectType: AnyObject> {
    public static func weakToStrongObjects() -> NSMapTable<KeyType, ObjectType> { fatalError() }
    public func object(forKey key: KeyType?) -> ObjectType? { fatalError() }
    public func setObject(_ object: ObjectType?, forKey key: KeyType?) { fatalError() }
    public func removeObject(forKey key: KeyType?) { fatalError() }
}
