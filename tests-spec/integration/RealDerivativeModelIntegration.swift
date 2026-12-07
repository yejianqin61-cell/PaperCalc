import Foundation
import MathEditorCore
import MathSolverCore
import PaperCalcUI

@main
struct RealDerivativeModelIntegration {
    static func check(function: String, expected: String) async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousDifferentiation: { expression, variable in
                try SymEngineDifferentiator.differentiate(expression, variable: variable)
            })
        }
        await MainActor.run {
            for key in ["d/dx", function, "1", "2", "+", "x", "x²", "="] { model.sendKey(key) }
        }
        for _ in 0..<100 {
            let result = await MainActor.run { model.calculationResult }
            if let result {
                guard result == expected else { fatalError("unexpected \(function) derivative: \(result)") }
                await MainActor.run {
                    guard let steps = model.derivativeExplanation,
                          steps.first?.contains("加法交换律") == true,
                          steps.contains(where: { $0.contains("> 0") }) else {
                        fatalError("missing \(function) explanation")
                    }
                    model.sendKey("AC")
                    guard model.derivativeExplanation == nil else { fatalError("stale explanation after clear") }
                }
                return
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        fatalError("\(function) derivative did not finish")
    }

    static func main() async throws {
        try await check(function: "ln", expected: "2*x/(12 + x**2)")
        try await check(function: "√", expected: "x/sqrt(12 + x**2)")
        print("real SymEngine derivative model integration: passed")
    }
}
