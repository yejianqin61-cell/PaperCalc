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
                logarithm: { try CalcEngine.logarithm(numerator: $0, denominator: $1, base10: $2) }
            )
                .safeAreaInset(edge: .top, spacing: 0) {
                    LibBFCalculationDemoView()
                }
                .preferredColorScheme(forceDark ? .dark : nil)
        }
    }
}
