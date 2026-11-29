import SwiftUI
import PaperCalcUI

@main
struct PaperCalcPrototypeApp: App {
    private let forceDark = CommandLine.arguments.contains("--dark-mode")

    var body: some Scene {
        WindowGroup {
            CalculatorScreen()
                .preferredColorScheme(forceDark ? .dark : nil)
        }
    }
}
