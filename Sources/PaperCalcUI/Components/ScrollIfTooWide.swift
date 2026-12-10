#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI

struct ScrollIfTooWide<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            content()
            ScrollView(.horizontal) {
                content()
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
    }
}
#endif
