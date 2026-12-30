#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI

extension View {
    func card() -> some View {
        padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14).fill(SemanticColors.editorBg))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(SemanticColors.keyBorder.opacity(0.35), lineWidth: 0.7)
            )
            .shadow(color: Color.black.opacity(0.05), radius: 6, y: 2)
    }
}
#endif
