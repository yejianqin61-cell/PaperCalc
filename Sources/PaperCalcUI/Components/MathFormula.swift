#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI
import SwiftMath

struct MathFormula: View {
    enum Source {
        case latex(String)
        case mathList(MTMathList)
    }

    private static let singleLineWidthLimit: CGFloat = 100_000

    let source: Source
    var fontSize: CGFloat = 24
    var colorName = "ink"

    @Environment(\.colorScheme) private var colorScheme

    init(latex: String, fontSize: CGFloat = 24, colorName: String = "ink") {
        self.source = .latex(latex)
        self.fontSize = fontSize
        self.colorName = colorName
    }

    init(mathList: MTMathList, fontSize: CGFloat = 24, colorName: String = "ink") {
        self.source = .mathList(mathList)
        self.fontSize = fontSize
        self.colorName = colorName
    }

    var body: some View {
        MathFormulaLabel(
            source: source,
            fontSize: fontSize,
            colorName: colorName,
            maxLayoutWidth: Self.singleLineWidthLimit
        )
        .id(colorScheme)
        .fixedSize(horizontal: true, vertical: true)
        .allowsHitTesting(false)
    }
}

#if canImport(UIKit)
import UIKit

private struct MathFormulaLabel: UIViewRepresentable {
    let source: MathFormula.Source
    let fontSize: CGFloat
    let colorName: String
    let maxLayoutWidth: CGFloat

    func makeUIView(context: Context) -> MTMathUILabel {
        let label = MTMathUILabel()
        label.backgroundColor = .clear
        label.isUserInteractionEnabled = false
        label.labelMode = .display
        label.contentInsets = UIEdgeInsets(top: 2, left: 1, bottom: 2, right: 1)
        label.preferredMaxLayoutWidth = maxLayoutWidth
        return label
    }

    func updateUIView(_ label: MTMathUILabel, context: Context) {
        label.fontSize = fontSize
        label.textColor = SemanticColors.mtColor(colorName)
        switch source {
        case let .latex(latex):
            label.latex = latex
        case let .mathList(mathList):
            label.mathList = mathList
        }
        label.preferredMaxLayoutWidth = maxLayoutWidth
        label.setNeedsDisplay()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: MTMathUILabel, context: Context) -> CGSize? {
        let raw = uiView.intrinsicContentSize
        let width = raw.width > 0 ? ceil(raw.width) : 0
        let height = raw.height > 0 ? ceil(raw.height) : 0
        return CGSize(width: width, height: height)
    }
}
#else
import AppKit

private struct MathFormulaLabel: NSViewRepresentable {
    let source: MathFormula.Source
    let fontSize: CGFloat
    let colorName: String
    let maxLayoutWidth: CGFloat

    func makeNSView(context: Context) -> MTMathUILabel {
        let label = MTMathUILabel()
        label.labelMode = .display
        label.contentInsets = NSEdgeInsets(top: 2, left: 1, bottom: 2, right: 1)
        label.preferredMaxLayoutWidth = maxLayoutWidth
        return label
    }

    func updateNSView(_ label: MTMathUILabel, context: Context) {
        label.fontSize = fontSize
        label.textColor = SemanticColors.mtColor(colorName)
        switch source {
        case let .latex(latex):
            label.latex = latex
        case let .mathList(mathList):
            label.mathList = mathList
        }
        label.preferredMaxLayoutWidth = maxLayoutWidth
        label.needsDisplay = true
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: MTMathUILabel, context: Context) -> CGSize? {
        let raw = nsView.intrinsicContentSize
        let width = raw.width > 0 ? ceil(raw.width) : 0
        let height = raw.height > 0 ? ceil(raw.height) : 0
        return CGSize(width: width, height: height)
    }
}
#endif
#endif
