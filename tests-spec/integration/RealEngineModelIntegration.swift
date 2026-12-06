import Foundation
import MathEditorCore
import MathSolverCore
import PaperCalcUI

@main
struct RealEngineModelIntegration {
    static func result(from model: CalculatorScreenModel) async throws -> String {
        for _ in 0..<100 {
            if let result = await MainActor.run(body: { model.calculationResult }) { return result }
            try await Task.sleep(for: .milliseconds(20))
        }
        fatalError("calculation did not finish")
    }

    static func main() async throws {
        guard CommandLine.arguments.count == 3 else { fatalError("expected phase and history path") }
        let store = CalculationHistoryStore(fileURL: URL(fileURLWithPath: CommandLine.arguments[2]))
        switch CommandLine.arguments[1] {
        case "write":
            let integer = FormulaNode.number("9223372036854775808")
            let atan = FormulaNode.function("atan", [.number("1")], close: .real)
            let snapshot = EditorSnapshot(expression: [integer, .operatorSymbol("+"), atan, .operatorSymbol("-"), integer], cursor: Cursor())
            let entry = CalculationHistoryEntry(snapshot: snapshot, formulaText: "large+atan(1)-large", result: "", angleUnit: "RAD", displayPrecision: 10)
            let model = await MainActor.run {
                CalculatorScreenModel(enableAnimation: false,
                    asynchronousExactIntegerProgram: { try CalcEngine.exactIntegerOrRatioProgram($0) },
                    asynchronousApproximateProgram: { try CalcEngine.approximateProgram($0) },
                    historyStore: store)
            }
            await MainActor.run { model.restoreHistory(entry); model.sendKey("=") }
            let firstResult = try await result(from: model)
            guard firstResult == "≈0.7853981634" else { fatalError("unexpected first result: \(firstResult)") }
            let saved = try store.load()
            guard saved.count == 1, saved[0].approximateValue == "0.7853981633974483096156608458198757210493" else {
                fatalError("history lost the internal approximation")
            }
            let variables = CalculationVariableStore(fileURL: URL(fileURLWithPath: CommandLine.arguments[2]).deletingLastPathComponent().appendingPathComponent("pi-sum-variables.json"))
            let sum = await MainActor.run {
                CalculatorScreenModel(enableAnimation: false,
                    asynchronousApproximateProgram: { try CalcEngine.approximateProgram($0) }, variableStore: variables)
            }
            await MainActor.run { for key in ["Σ", "k", "=", "1", "→", "3", "→", "k", "π", "="] { sum.sendKey(key) } }
            let exactSum = try await result(from: sum)
            guard exactSum == "6π" else { fatalError("unexpected exact pi sum: \(exactSum)") }
            var decimalReady = false
            for _ in 0..<100 {
                if await MainActor.run(body: { sum.canToggleCalculationFormat }) { decimalReady = true; break }
                try await Task.sleep(for: .milliseconds(20))
            }
            guard decimalReady else { fatalError("pi sum decimal did not become available") }
            await MainActor.run {
                sum.toggleCalculationFormat()
                precondition(sum.calculationResult == "18.84955592", "unexpected pi sum decimal")
                sum.setDisplayPrecision(20)
                precondition(sum.calculationResult == "18.849555921538759431", "unexpected 20-digit pi sum decimal")
                sum.toggleCalculationFormat()
                precondition(sum.calculationResult == "6π", "pi sum did not return to exact form")
                for key in ["STO→", "A"] { sum.sendKey(key) }
            }
            guard try variables.load()["A"] == "≈18.84955592153875943077586029967701730518" else {
                fatalError("pi sum variable lost its internal approximation")
            }
            print("real engine pi sum variable storage: passed")
            print("real engine pi sum format switching: passed")
            print("real engine history write: passed")
        case "read":
            let reopened = await MainActor.run {
                CalculatorScreenModel(enableAnimation: false,
                    asynchronousApproximateProgram: { try CalcEngine.approximateProgram($0) },
                    historyStore: store)
            }
            await MainActor.run { for key in ["ANS", "+", "1", "="] { reopened.sendKey(key) } }
            let reusedResult = try await result(from: reopened)
            guard reusedResult == "≈1.785398163" else { fatalError("unexpected reused result: \(reusedResult)") }
            guard try store.load().count == 2 else { fatalError("reused result was not saved") }
            print("real engine history and ANS after process restart: passed")
        default:
            fatalError("unknown integration phase")
        }
    }
}
