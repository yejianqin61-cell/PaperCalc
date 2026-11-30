import SwiftUI
import PaperCalcUI

@main
struct PaperCalcPrototypeApp: App {
    private let forceDark = CommandLine.arguments.contains("--dark-mode")

    var body: some Scene {
        WindowGroup {
            CalculatorScreen()
                .safeAreaInset(edge: .top, spacing: 0) {
                    LibBFCalculationDemoView()
                }
                .preferredColorScheme(forceDark ? .dark : nil)
        }
    }
}
