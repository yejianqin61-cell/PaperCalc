import Foundation
import MathEditorCore
import MathSolverCore
import PaperCalcUI

@main
struct RealEngineModelIntegration {
    static func main() async throws {
        let integer = FormulaNode.number("9223372036854775808")
        let atan = FormulaNode.function("atan", [.number("1")], close: .real)
        let snapshot = EditorSnapshot(expression: [integer, .operatorSymbol("+"), atan, .operatorSymbol("-"), integer], cursor: Cursor())
        let entry = CalculationHistoryEntry(snapshot: snapshot, formulaText: "large+atan(1)-large", result: "", angleUnit: "DEG", displayPrecision: 10)
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false,
                asynchronousExactIntegerProgram: { try CalcEngine.exactIntegerOrRatioProgram($0) },
                asynchronousApproximateProgram: { try CalcEngine.approximateProgram($0) })
        }
        await MainActor.run { model.restoreHistory(entry); model.sendKey("=") }
        for _ in 0..<100 {
            if let result = await MainActor.run(body: { model.calculationResult }) {
                guard result == "≈45" else { fatalError("unexpected result: \(result)") }
                print("real engine model integration: passed")
                return
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        fatalError("calculation did not finish")
    }
}
