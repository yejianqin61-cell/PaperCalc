#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI

struct PaperDotGrid: View {
    var body: some View {
        Canvas { context, size in
            let step: CGFloat = 16
            let dotSize: CGFloat = 1.4
            var path = Path()
            var y: CGFloat = step * 0.5
            while y < size.height {
                var x: CGFloat = step * 0.5
                while x < size.width {
                    path.addEllipse(in: CGRect(x: x - dotSize * 0.5, y: y - dotSize * 0.5, width: dotSize, height: dotSize))
                    x += step
                }
                y += step
            }
            context.fill(path, with: .color(SemanticColors.inkSecondary.opacity(0.11)))
        }
        .allowsHitTesting(false)
    }
}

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
