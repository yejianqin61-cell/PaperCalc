import SwiftUI
import MathSolverCore

struct LibBFCalculationDemoView: View {
    @State private var result = "Calculating…"

    var body: some View {
        HStack {
            Text("libbf · 2^0.5")
                .font(.system(size: 13, weight: .semibold))
            Spacer(minLength: 8)
            Text(result)
                .font(.system(size: 13, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .accessibilityIdentifier("libbf-demo-result")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.thinMaterial)
        .task {
            do {
                result = try await Task.detached(priority: .userInitiated) {
                    try CalcEngine.power(base: "2", exponent: "0.5", precision: 40)
                }.value
            } catch {
                result = "Calculation failed"
            }
        }
    }
}
