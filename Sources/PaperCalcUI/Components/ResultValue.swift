#if canImport(SwiftUI) && (canImport(UIKit) || canImport(AppKit))
import SwiftUI

struct ResultValue: View {
    let text: String
    var fontSize: CGFloat = 30
    var colorName = "ink"

    var body: some View {
        if let latex = ResultTypesetter.latex(for: text) {
            MathFormula(latex: latex, fontSize: fontSize, colorName: colorName)
        } else {
            Text(text)
                .font(.title3)
                .foregroundStyle(colorName == "ink" ? SemanticColors.ink : SemanticColors.inkSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
    }
}
#endif
