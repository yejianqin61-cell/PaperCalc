#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

enum Clipboard {
    @MainActor
    static func copy(_ text: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = text
        #else
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
    }
}
#endif
