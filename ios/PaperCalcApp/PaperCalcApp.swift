import SwiftUI
import PaperCalcUI
import MathSolverCore

@main
struct PaperCalcPrototypeApp: App {
    private let forceDark = CommandLine.arguments.contains("--dark-mode")

    var body: some Scene {
        WindowGroup {
            CalculatorScreen(
                squareRoot: { try CalcEngine.squareRoot($0) },
                squareRootFraction: { try CalcEngine.squareRoot(numerator: $0, denominator: $1) },
                factorial: { try CalcEngine.factorial($0) },
                logarithm: { try CalcEngine.logarithm(numerator: $0, denominator: $1, base10: $2) },
                arbitraryLogarithm: {
                    try CalcEngine.logarithm(numerator: $0, denominator: $1,
                                             baseNumerator: $2, baseDenominator: $3)
                },
                trigonometric: {
                    try CalcEngine.trigonometric($0 == "sin" ? .sin : .cos,
                                                  numerator: $1, denominator: $2, degrees: $3)
                }
            )
                .safeAreaInset(edge: .top, spacing: 0) {
                    LibBFCalculationDemoView()
                }
                .preferredColorScheme(forceDark ? .dark : nil)
        }
    }
}
