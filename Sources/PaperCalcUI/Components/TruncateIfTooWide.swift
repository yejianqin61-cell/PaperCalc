#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI

struct TruncateIfTooWide<Content: View>: View {
    let plainText: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            content()
            Text(plainText)
                .lineLimit(1)
        }
    }
}
#endif
