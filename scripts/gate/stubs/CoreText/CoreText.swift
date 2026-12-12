import Foundation

public typealias CFIndex = Int

public final class CTLine {}

public func CTLineGetOffsetForStringIndex(_ line: CTLine, _ charIndex: CFIndex, _ secondaryOffset: UnsafeMutablePointer<CGFloat>?) -> CGFloat {
    fatalError()
}
