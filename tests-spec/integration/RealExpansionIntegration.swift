import Foundation
import MathEditorCore
import MathSolverCore
import PaperCalcUI

@main
struct RealExpansionIntegration {
    static func main() async throws {
        let snapshot = EditorSnapshot(expression: [.power([.variable("x"), .operatorSymbol("+"), .number("1")], [.number("2")])], cursor: Cursor())
        let coordinator = await MainActor.run { PolynomialExpansionCoordinator() }
        await MainActor.run {
            coordinator.start(snapshot) { try SymEngineExpander.expand($0) }
        }
        for _ in 0..<100 {
            let state = await MainActor.run { coordinator.state }
            if case let .success(value) = state {
                guard value == "1 + 2*x + x**2" else { fatalError("unexpected expansion: \(value)") }
                print("real SymEngine expansion coordinator integration: passed")
                return
            }
            if state == .failure || state == .timedOut { fatalError("expansion failed: \(state)") }
            try await Task.sleep(for: .milliseconds(20))
        }
        fatalError("expansion did not finish")
    }
}
