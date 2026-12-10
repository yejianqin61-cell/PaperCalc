#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import SwiftMath

struct MathFormula: View {
    let latex: String
    var fontSize: CGFloat = 24
    var colorName = "ink"

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        MathFormulaLabel(latex: latex, fontSize: fontSize, colorName: colorName)
            .id(colorScheme)
            .allowsHitTesting(false)
    }
}

#if canImport(UIKit)
import UIKit

private struct MathFormulaLabel: UIViewRepresentable {
    let latex: String
    let fontSize: CGFloat
    let colorName: String

    func makeUIView(context: Context) -> MTMathUILabel {
        let label = MTMathUILabel()
        label.backgroundColor = .clear
        label.isUserInteractionEnabled = false
        label.labelMode = .display
        return label
    }

    func updateUIView(_ label: MTMathUILabel, context: Context) {
        label.fontSize = fontSize
        label.textColor = SemanticColors.mtColor(colorName)
        label.latex = latex
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: MTMathUILabel, context: Context) -> CGSize? {
        uiView.intrinsicContentSize
    }
}
#else
import AppKit

private struct MathFormulaLabel: NSViewRepresentable {
    let latex: String
    let fontSize: CGFloat
    let colorName: String

    func makeNSView(context: Context) -> MTMathUILabel {
        let label = MTMathUILabel()
        label.labelMode = .display
        return label
    }

    func updateNSView(_ label: MTMathUILabel, context: Context) {
        label.fontSize = fontSize
        label.textColor = SemanticColors.mtColor(colorName)
        label.latex = latex
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: MTMathUILabel, context: Context) -> CGSize? {
        nsView.intrinsicContentSize
    }
}
#endif
#endif
