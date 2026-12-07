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
                try await checkBoundEditorInput()
                print("real SymEngine expansion coordinator integration: passed")
                return
            }
            if state == .failure || state == .timedOut { fatalError("expansion failed: \(state)") }
            try await Task.sleep(for: .milliseconds(20))
        }
        fatalError("expansion did not finish")
    }

    static func checkBoundEditorInput() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let variables = CalculationVariableStore(fileURL: directory.appendingPathComponent("variables.json"))
        try variables.set("A", value: "2")
        let model = await MainActor.run { CalculatorScreenModel(enableAnimation: false, variableStore: variables) }
        let snapshot = await MainActor.run {
            for key in ["(", "x", "+", "A", ")", "x²"] { model.sendKey(key) }
            guard model.snapshot != model.graphSnapshot else { fatalError("binding not resolved") }
            return model.graphSnapshot
        }
        let coordinator = await MainActor.run { PolynomialExpansionCoordinator() }
        await MainActor.run { coordinator.start(snapshot) { try SymEngineExpander.expand($0) } }
        for _ in 0..<100 {
            let state = await MainActor.run { coordinator.state }
            if case let .success(value) = state {
                guard value == "4 + 4*x + x**2" else { fatalError("unexpected bound expansion: \(value)") }
                return
            }
            if state == .failure || state == .timedOut { fatalError("bound expansion failed: \(state)") }
            try await Task.sleep(for: .milliseconds(20))
        }
        fatalError("bound expansion did not finish")
    }
}
