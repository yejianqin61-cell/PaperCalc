import Foundation
import MathEditorCore
import MathSolverCore
import PaperCalcUI

@main
struct RealEquationModelIntegration {
    static func calculateBoundCubic() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let variables = CalculationVariableStore(fileURL: directory.appendingPathComponent("variables.json"))
        try variables.set("A", value: "2")
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, variable in
                try SymEnginePolynomialSolver.solveRealPolynomial(expression, variable: variable)
            }, variableStore: variables)
        }
        let keys = ["(", "x", "-", "A", ")", "(", "x", "x²", "+", "1", ")", "=", "0", "="]
        await MainActor.run { for key in keys { model.sendKey(key) } }
        for _ in 0..<100 {
            if let result = await MainActor.run(body: { model.calculationResult }) {
                guard result == "x = 2" else { fatalError("unexpected bound cubic result: \(result)") }
                await MainActor.run {
                    guard model.equationExplanation != nil else { fatalError("missing bound cubic explanation") }
                    for key in ["AC", "ANS", "+", "1", "="] { model.sendKey(key) }
                    guard model.answerError == nil, model.calculationResult == "3" else { fatalError("bound cubic ANS failed") }
                }
                return
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        fatalError("bound cubic equation did not finish")
    }
    static func calculateCubic(keys: [String], expected: String, decimal: String? = nil, answer: String? = nil) async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, variable in
                try SymEnginePolynomialSolver.solveRealPolynomial(expression, variable: variable)
            })
        }
        await MainActor.run { for key in keys { model.sendKey(key) } }
        for _ in 0..<100 {
            if let result = await MainActor.run(body: { model.calculationResult }) {
                guard result == expected else { fatalError("unexpected cubic result: \(result)") }
                let steps = await MainActor.run { model.equationExplanation }
                guard steps?.contains(where: { $0.contains("精确除法") }) == true else { fatalError("missing cubic explanation") }
                if let decimal {
                    await MainActor.run {
                        guard model.canToggleCalculationFormat else { fatalError("cubic decimal unavailable") }
                        model.toggleCalculationFormat()
                        guard model.calculationResult == decimal, model.equationExplanation != nil else { fatalError("unexpected cubic decimal") }
                        model.toggleCalculationFormat()
                        guard model.calculationResult == expected else { fatalError("cubic exact result not restored") }
                    }
                }
                if let answer {
                    await MainActor.run {
                        for key in ["AC", "ANS", "+", "1", "="] { model.sendKey(key) }
                        guard model.answerError == nil, model.calculationResult == answer else { fatalError("cubic ANS reuse failed") }
                    }
                }
                return
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        fatalError("cubic equation did not finish")
    }
    static func calculate(_ keys: [String], expected: String, explanation: String, decimal: String? = nil) async throws {
        let model = await MainActor.run {
            CalculatorScreenModel(enableAnimation: false, asynchronousEquationSolver: { expression, variable in
                try SymEnginePolynomialSolver.solveRealPolynomial(expression, variable: variable)
            })
        }
        await MainActor.run { for key in keys { model.sendKey(key) } }
        for _ in 0..<100 {
            if let result = await MainActor.run(body: { model.calculationResult }) {
                guard result == expected else { fatalError("unexpected equation result: \(result)") }
                let steps = await MainActor.run { model.equationExplanation }
                guard steps?.contains(where: { $0.contains(explanation) }) == true else { fatalError("missing verified explanation") }
                if let decimal {
                    await MainActor.run {
                        model.setDisplayPrecision(30)
                        guard model.canToggleCalculationFormat else { fatalError("radical decimal unavailable") }
                        model.toggleCalculationFormat()
                        guard model.calculationResult == decimal else { fatalError("unexpected radical decimal: \(String(describing: model.calculationResult))") }
                        guard model.equationExplanation != nil else { fatalError("missing decimal explanation") }
                        model.toggleCalculationFormat()
                        guard model.calculationResult == expected else { fatalError("exact radical not restored") }
                    }
                }
                return
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        fatalError("equation did not finish")
    }

    static func main() async throws {
        try await calculateBoundCubic()
        try await calculateCubic(keys: ["(", "x", "-", "1", ")", "(", "x", "-", "2", ")", "(", "x", "-", "3", ")", "=", "0", "="], expected: "x = 1, 2, 3")
        try await calculateCubic(keys: ["x", "(", "x", "x²", "-", "2", ")", "=", "0", "="], expected: "x = -sqrt(2), 0, sqrt(2)", decimal: "x ≈ -1.414213562, 0, 1.414213562")
        try await calculateCubic(keys: ["(", "x", "+", "1", ")", "(", "2", "x", "-", "1", ")", "(", "3", "x", "-", "1", ")", "=", "0", "="], expected: "x = -1, 1/3, 1/2", decimal: "x ≈ -1, 0.3333333333, 0.5")
        try await calculateCubic(keys: ["(", "x", "-", "2", ")", "(", "x", "x²", "+", "1", ")", "=", "0", "="], expected: "x = 2", answer: "3")
        try await calculateCubic(keys: ["(", "2", "x", "-", "1", ")", "(", "3", "x", "-", "1", ")", "(", "4", "x", "-", "1", ")", "=", "0", "="], expected: "x = 1/4, 1/3, 1/2", decimal: "x ≈ 0.25, 0.3333333333, 0.5")
        try await calculateCubic(keys: ["(", "2", "x", "-", "1", ")", "(", "x", "x²", "-", "2", ")", "=", "0", "="], expected: "x = -sqrt(2), 1/2, sqrt(2)", decimal: "x ≈ -1.414213562, 0.5, 1.414213562")
        try await calculateCubic(keys: ["(", "2", "x", "-", "1", ")", "(", "x", "x²", "+", "1", ")", "=", "0", "="], expected: "x = 1/2", answer: "3/2")
        try await calculate(["x", "x²", "+", "2", "=", "0", "="], expected: "无实数解", explanation: "没有实数解")
        try await calculate(["x", "x²", "=", "4", "="], expected: "x = -2, 2", explanation: "x = -2, 2")
        try await calculate(["x", "x²", "=", "2", "="], expected: "x = -sqrt(2), sqrt(2)", explanation: "sqrt(2)")
        try await calculate(["2", "x", "x²", "=", "1", "="], expected: "x = -1/2*sqrt(2), 1/2*sqrt(2)", explanation: "sqrt(2)", decimal: "x ≈ -0.707106781186547524400844362105, 0.707106781186547524400844362105")
        try await calculate(["x", "x²", "=", "8", "="], expected: "x = -2*sqrt(2), 2*sqrt(2)", explanation: "2*sqrt(2)")
        print("real SymEngine equation model integration: passed")
    }
}
